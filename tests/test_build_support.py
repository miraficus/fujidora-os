"""Checks that do not build an ISO or need root/network/Podman."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('prepare', ROOT / 'scripts/prepare-description.py')
prepare = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prepare)


def executable(path, text):
    path.write_text(text)
    path.chmod(0o755)
    return path


class DescriptionTest(unittest.TestCase):
    def test_build_only_rpm_repo_and_duplicate_rejection(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            xml = base / 'config.xml'
            xml.write_bytes((ROOT / 'config.xml').read_bytes())
            repo = base / 'local rpm repo'
            (repo / 'repodata').mkdir(parents=True)
            (repo / 'repodata/repomd.xml').write_text('<repomd/>')
            (repo / 'RPM-GPG-KEY-fujidora-local.asc').write_text('public-key-fixture')
            prepare.prepare(xml, repo)
            root = ET.parse(xml).getroot()
            entry = root.find("repository[@alias='fujidora-regreet-build']")
            self.assertEqual(entry.get('imageinclude'), 'false')
            self.assertEqual(entry.get('package_gpgcheck'), 'true')
            self.assertEqual(entry.find('source/signing').get('key'), (repo / 'RPM-GPG-KEY-fujidora-local.asc').resolve().as_uri())
            self.assertEqual(entry.find('source').get('path'), 'dir://' + str(repo.resolve()))
            self.assertLess(list(root).index(entry), next(i for i, x in enumerate(root) if x.tag == 'packages'))
            with self.assertRaises(ValueError):
                prepare.prepare(xml, repo)

    def test_missing_metadata_leaves_description_unchanged(self):
        with tempfile.TemporaryDirectory() as directory:
            xml = Path(directory) / 'config.xml'
            original = (ROOT / 'config.xml').read_bytes()
            xml.write_bytes(original)
            with self.assertRaises(ValueError):
                prepare.prepare(xml, Path(directory))
            self.assertEqual(xml.read_bytes(), original)

    def test_missing_local_key_leaves_description_unchanged(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            xml = base / 'config.xml'
            original = (ROOT / 'config.xml').read_bytes()
            xml.write_bytes(original)
            (base / 'repodata').mkdir()
            (base / 'repodata/repomd.xml').write_text('<repomd/>')
            with self.assertRaisesRegex(ValueError, 'signing certificate'):
                prepare.prepare(xml, base)
            self.assertEqual(xml.read_bytes(), original)

    def test_every_remote_repo_declares_package_trust(self):
        root = ET.parse(ROOT / 'config.xml').getroot()
        self.assertEqual(root.findtext('preferences/release-version'), '45')
        self.assertEqual(root.findtext('preferences/rpm-check-signatures'), 'true')
        for repo in root.findall('repository'):
            self.assertEqual(repo.get('package_gpgcheck'), 'true')
            self.assertTrue(repo.findall('source/signing'), repo.get('alias'))
        for alias in ['fedora', 'fedora-updates']:
            key = root.find(f"repository[@alias='{alias}']/source/signing").get('key')
            self.assertTrue(key.endswith('/fedora/RPM-GPG-KEY-fedora-45-primary'))

    def test_install_base_has_no_live_credentials(self):
        root = ET.parse(ROOT / 'config.xml').getroot()
        self.assertIsNone(root.find('users'))
        self.assertEqual(root.find('preferences/type').get('flags'), 'dmsquash')
        packages = {p.get('name') for p in root.findall('packages/package')}
        self.assertTrue({'dracut-live', 'anaconda-live', 'anaconda-webui', 'regreet-miraficus', 'kernel', 'kernel-cachyos'} <= packages)
        self.assertFalse({'dracut-kiwi-live', 'calamares', 'ReGreet'} & packages)
        for source in root.findall('repository/source'):
            self.assertNotIn('44', source.get('path'))
            self.assertNotIn('mystical-devil', source.get('path'))


class LocalRpmSigningTest(unittest.TestCase):
    def test_signing_uses_a_copy_and_cleans_private_material(self):
        for verification_status in ['0', '1']:
            with self.subTest(verification_status=verification_status), tempfile.TemporaryDirectory() as directory:
                base = Path(directory)
                bindir = base / 'bin'
                bindir.mkdir()
                gpg = """#!/usr/bin/python3
import os,sys
from pathlib import Path
home=Path(os.environ['GNUPGHOME'])
if '--quick-generate-key' in sys.argv:
    (home/'private-keys-v1.d').mkdir()
    (home/'private-keys-v1.d/key').write_text('private-fixture')
    Path(os.environ['TEST_PRIVATE_HOME']).write_text(str(home))
elif '--list-secret-keys' in sys.argv:
    print('fpr:::::::::0123456789ABCDEF0123456789ABCDEF01234567:')
elif '--export' in sys.argv:
    print('public-key-fixture')
"""
                executable(bindir / 'gpg', gpg)
                executable(bindir / 'gpgconf', '#!/bin/sh\nexit 0\n')
                executable(bindir / 'rpmsign', """#!/usr/bin/python3
import json,os,sys
from pathlib import Path
Path(os.environ['TEST_SIGN_ARGS']).write_text(json.dumps(sys.argv[1:]))
with open(sys.argv[-1],'ab') as package:package.write(b'signature-fixture')
""")
                executable(bindir / 'rpm', '#!/bin/sh\nexit 0\n')
                executable(bindir / 'rpmkeys', '#!/bin/sh\ncase "$*" in *--checksig*) exit "$TEST_VERIFY_STATUS" ;; esac\n')
                original = base / 'original.rpm'
                original.write_bytes(b'package-fixture')
                env = dict(os.environ, PATH=str(bindir)+':'+os.environ['PATH'], TEST_PRIVATE_HOME=str(base/'home-path'), TEST_SIGN_ARGS=str(base/'args'), TEST_VERIFY_STATUS=verification_status)
                result = subprocess.run(['bash', str(ROOT/'scripts/sign-local-rpm.sh'), str(original), str(base/'signed.rpm'), str(base/'public.asc')], env=env)
                self.assertEqual(result.returncode, int(verification_status))
                self.assertEqual(original.read_bytes(), b'package-fixture')
                self.assertEqual((base/'signed.rpm').read_bytes(), b'package-fixturesignature-fixture')
                self.assertEqual((base/'public.asc').read_text(), 'public-key-fixture\n')
                self.assertFalse(Path((base/'home-path').read_text()).exists())
                args = json.loads((base/'args').read_text())
                self.assertIn('_openpgp_sign_id 0123456789ABCDEF0123456789ABCDEF01234567', args)
                self.assertIn('--addsign', args)

    def test_signing_rejects_overwriting_original(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory)/'input.rpm'
            source.write_bytes(b'original')
            result = subprocess.run(['bash',str(ROOT/'scripts/sign-local-rpm.sh'),str(source),str(source),str(Path(directory)/'key')],capture_output=True)
            self.assertEqual(result.returncode,2)
            self.assertEqual(source.read_bytes(),b'original')


class LiveBootTest(unittest.TestCase):
    def run_script(self, relative, cmdline, commands, initrd=False):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            (base / 'cmdline').write_text(cmdline)
            (base / 'greetd.toml').write_text('[default_session]\ncommand="regreet-miraficus"\n')
            bindir = base / 'bin'
            bindir.mkdir()
            log = base / 'log'
            for name, body in commands.items():
                executable(bindir / name, '#!/bin/sh\n' + body)
            source = (ROOT / relative).read_text().replace('/proc/cmdline', str(base / 'cmdline')).replace('/etc/greetd/config.toml', str(base / 'greetd.toml'))
            script = executable(base / 'script', source)
            env = dict(os.environ, PATH=str(bindir) + ':' + os.environ['PATH'], TEST_LOG=str(log), SYSTEMD_IN_INITRD=str(int(initrd)))
            subprocess.run([str(script), str(base / 'generated')], env=env, check=True)
            files = {str(p.relative_to(base / 'generated')): p.read_text() for p in (base / 'generated').rglob('*') if p.is_file() and not p.is_symlink()}
            return log.read_text() if log.exists() else '', files

    def test_generator_requires_complete_live_boot_and_skips_initrd(self):
        path = 'root/usr/lib/systemd/system-generators/fujidora-live-autologin'
        for cmdline in ['', 'root=UUID=abc', 'rd.live.image', 'root=live:CDLABEL=CDROM', 'rd.live.image=0 root=live:CDLABEL=CDROM']:
            with self.subTest(cmdline=cmdline):
                self.assertEqual(self.run_script(path, cmdline, {})[1], {})
        live = 'rd.live.image root=live:CDLABEL=CDROM'
        self.assertEqual(self.run_script(path, live, {}, initrd=True)[1], {})
        files = self.run_script(path, live, {})[1]
        dropin = files['greetd.service.d/50-live-autologin.conf']
        self.assertIn('Requires=fujidora-live-setup.service', dropin)
        self.assertIn('After=fujidora-live-setup.service', dropin)
        self.assertIn('ExecStartPre=/usr/bin/chcon', dropin)
        self.assertIn('user = "liveuser"', files['fujidora-greetd.toml'])

    def test_live_account_creation_is_runtime_only_and_idempotent(self):
        path = 'root/usr/local/libexec/fujidora-live-setup'
        commands = {
            'id': 'exit 1\n',
            'useradd': 'printf "useradd %s\\n" "$*" >> "$TEST_LOG"\n',
            'install': 'printf "install live rule\\n" >> "$TEST_LOG"\n',
            'runuser': 'printf "runuser %s\\n" "$*" >> "$TEST_LOG"\n',
            'restorecon': 'printf "restorecon live rule\\n" >> "$TEST_LOG"\n',
            'chpasswd': 'read -r credentials\nprintf "chpasswd called\\n" >> "$TEST_LOG"\n',
        }
        for cmdline in ['', 'root=UUID=abc', 'rd.live.image', 'root=live:CDLABEL=CDROM', 'rd.live.image=0 root=live:CDLABEL=CDROM']:
            self.assertEqual(self.run_script(path, cmdline, commands)[0], '')
        live = 'rd.live.image root=live:CDLABEL=CDROM'
        log = self.run_script(path, live, commands)[0]
        self.assertIn('--groups wheel', log)
        self.assertIn('chpasswd called', log)
        self.assertIn('install live rule', log)
        self.assertIn('restorecon live rule', log)
        for key in ['Autolock', 'LockOnResume', 'LockOnStart']:
            self.assertIn('--key ' + key + ' --type bool false', log)
        self.assertFalse((ROOT/'root/etc/skel/.config/kscreenlockerrc').exists())
        existing_log = self.run_script(path, live, dict(commands, id='exit 0\n'))[0]
        self.assertNotIn('chpasswd called', existing_log)
        self.assertNotIn('useradd', existing_log)
        self.assertIn('install live rule', existing_log)


class InstallerSessionTest(unittest.TestCase):
    def test_imports_display_before_liveinst_and_preserves_arguments(self):
        for cmdline in ['root=UUID=installed', 'rd.live.image root=live:CDLABEL=CDROM']:
            with tempfile.TemporaryDirectory() as directory:
                base = Path(directory)
                (base/'cmdline').write_text(cmdline)
                executable(base/'systemctl', '#!/bin/sh\nprintf "systemctl %s\\n" "$*" >> "$TEST_LOG"\n')
                liveinst = executable(base/'liveinst', '#!/bin/sh\nprintf "liveinst %s\\n" "$*" >> "$TEST_LOG"\n')
                source = (ROOT/'root/usr/local/bin/fujidora-installer').read_text()
                script = executable(base/'launcher', source.replace('/proc/cmdline', str(base/'cmdline')).replace('/usr/bin/liveinst', str(liveinst)))
                env = dict(os.environ, PATH=str(base)+':'+os.environ['PATH'], WAYLAND_DISPLAY='wayland-0', XDG_RUNTIME_DIR='/run/user/1000', TEST_LOG=str(base/'log'))
                env.pop('DISPLAY', None)
                subprocess.run([str(script), '--test-argument'], env=env, check=True)
                log = (base/'log').read_text() if (base/'log').exists() else ''
                if 'rd.live.image' in cmdline:
                    self.assertEqual(log.splitlines(), ['systemctl --user import-environment WAYLAND_DISPLAY XDG_RUNTIME_DIR', 'liveinst --test-argument'])
                else:
                    self.assertEqual(log, '')


class InstalledKernelTest(unittest.TestCase):
    def test_selects_cachyos_or_signed_fedora_for_secure_boot(self):
        post = (ROOT / 'root/usr/share/anaconda/post-scripts/90-fujidora-kernel.ks').read_text()
        body = post.split('%post --erroronfail\n', 1)[1].split('%end', 1)[0]
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            boot = base / 'boot'
            boot.mkdir()
            for version in ['7.3.0-cachyos1.fc45.x86_64', '7.3.2-cachyos1.fc45.x86_64', '7.3.1-300.fc45.x86_64']:
                (boot / ('vmlinuz-' + version)).touch()
            executable(base / 'grub2-editenv', '#!/bin/sh\nexit 0\n')
            executable(base / 'mokutil', '#!/bin/sh\nprintf "%s" "$TEST_SB"\n')
            executable(base / 'grubby', '#!/bin/sh\nprintf "%s" "$*" > "$TEST_LOG"\n')
            script = executable(base / 'post', '#!/bin/sh\n' + body.replace('/boot', str(boot)))
            env = dict(os.environ, PATH=str(base) + ':' + os.environ['PATH'], TEST_LOG=str(base / 'log'))
            for state, expected in [('SecureBoot disabled', '7.3.2-cachyos1.fc45.x86_64'), ('SecureBoot enabled', '7.3.1-300.fc45.x86_64')]:
                subprocess.run([str(script)], env=dict(env, TEST_SB=state), check=True)
                self.assertEqual((base / 'log').read_text(), '--set-default=' + str(boot / ('vmlinuz-' + expected)))


class InstalledCleanupTest(unittest.TestCase):
    def test_removes_only_installer_packages_offline_and_cleans_target_launchers(self):
        snippet = (ROOT/'root/usr/share/anaconda/post-scripts/95-fujidora-live-cleanup.ks').read_text()
        body = snippet.split('%post --interpreter=/bin/bash --erroronfail\n', 1)[1].split('%end', 1)[0]
        for package_list, failure in [('anaconda\nanaconda-live\nanaconda-core\nanaconda-webui\nfirefox\nsteam\nkernel-cachyos\nplasma-desktop\n', False), ('steam\nkernel-cachyos\n', False), ('anaconda-live\nfirefox\n', True)]:
            with tempfile.TemporaryDirectory() as directory:
                base = Path(directory)
                bindir = base/'bin'
                bindir.mkdir()
                executable(bindir/'rpm', '#!/usr/bin/python3\nimport os\nprint(os.environ["TEST_PACKAGES"],end="")\n')
                executable(bindir/'dnf5', '#!/usr/bin/python3\nimport json,os,sys\nopen(os.environ["TEST_DNF_LOG"],"w").write(json.dumps(sys.argv[1:]))\nsys.exit(int(os.environ["TEST_DNF_FAILURE"]))\n')
                target = base/'target'
                launcher = target/'usr/local/share/applications/fujidora-installer.desktop'
                launcher.parent.mkdir(parents=True)
                launcher.write_text('fixture')
                script = executable(base/'cleanup', '#!/bin/bash\n'+body.replace('/usr/local/', str(target/'usr/local')+'/').replace('/etc/skel/', str(target/'etc/skel')+'/'))
                env = dict(os.environ, PATH=str(bindir)+':'+os.environ['PATH'], TEST_PACKAGES=package_list, TEST_DNF_LOG=str(base/'dnf-log'), TEST_DNF_FAILURE=str(int(failure)))
                result = subprocess.run([str(script)], env=env)
                self.assertEqual(result.returncode, int(failure))
                self.assertEqual(launcher.exists(), failure)
                if 'anaconda' in package_list:
                    args = json.loads((base/'dnf-log').read_text())
                    self.assertEqual(args[:4], ['-y', '--disable-repo=*', 'remove', '--no-autoremove'])
                    self.assertEqual(set(args[4:]), {p for p in package_list.splitlines() if p.startswith('anaconda') or p == 'firefox'})
                else:
                    self.assertFalse((base/'dnf-log').exists())


class LoginSessionsTest(unittest.TestCase):
    def test_vm_cursor_override_is_limited_to_greeter(self):
        for virtual_machine in [True, False]:
            with tempfile.TemporaryDirectory() as directory:
                base = Path(directory)
                executable(base/'systemd-detect-virt', '#!/bin/sh\nexit '+str(0 if virtual_machine else 1)+'\n')
                executable(base/'dbus-run-session', '#!/usr/bin/python3\nimport os,json,sys\nopen(os.environ["TEST_LOG"],"w").write(json.dumps({"args":sys.argv[1:],"cursor":os.getenv("WLR_NO_HARDWARE_CURSORS"),"theme":os.getenv("XCURSOR_THEME")}))\n')
                env = dict(os.environ, PATH=str(base)+':'+os.environ['PATH'], TEST_LOG=str(base/'log'))
                env.pop('WLR_NO_HARDWARE_CURSORS', None)
                subprocess.run([str(ROOT/'root/usr/local/bin/fujidora-greeter')], env=env, check=True)
                result = json.loads((base/'log').read_text())
                self.assertEqual(result['cursor'], '1' if virtual_machine else None)
                self.assertEqual(result['theme'], 'breeze_cursors')
                self.assertEqual(result['args'][:6], ['--', 'cage', '-s', '-mlast', '-d', '--'])
                self.assertIn('regreet-miraficus', result['args'])

    def test_standalone_game_session_clears_nested_display_and_keeps_exit_status(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            executable(base/'gamescope', '#!/bin/sh\nexit 0\n')
            executable(base/'steam', '#!/bin/sh\nexit 0\n')
            executable(base/'dbus-run-session', '#!/usr/bin/python3\nimport os,json,sys\nopen(os.environ["TEST_LOG"],"w").write(json.dumps({"args":sys.argv[1:],"display":os.getenv("DISPLAY"),"wayland":os.getenv("WAYLAND_DISPLAY"),"desktop":os.getenv("XDG_CURRENT_DESKTOP")}))\nsys.exit(42)\n')
            env = dict(os.environ, PATH=str(base)+':'+os.environ['PATH'], TEST_LOG=str(base/'log'), XDG_STATE_HOME=str(base/'state'), DISPLAY=':old', WAYLAND_DISPLAY='old-wayland')
            result = subprocess.run([str(ROOT/'root/usr/local/bin/fujidora-steam-session')], env=env)
            self.assertEqual(result.returncode, 42)
            invocation = json.loads((base/'log').read_text())
            self.assertEqual(invocation['args'], ['--', 'gamescope', '--backend', 'drm', '-e', '--', 'steam', '-gamepadui'])
            self.assertIsNone(invocation['display'])
            self.assertIsNone(invocation['wayland'])
            self.assertEqual(invocation['desktop'], 'gamescope')
            self.assertTrue((base/'state/fujidora/steam-session.log').is_file())


class LocalWrapperTest(unittest.TestCase):
    def test_rootful_podman_and_paths_with_spaces(self):
        with tempfile.TemporaryDirectory(prefix='fujidora test ') as directory:
            base = Path(directory)
            bindir = base / 'bin'
            bindir.mkdir()
            executable(bindir / 'sudo', '#!/bin/sh\nexport TEST_VIA_SUDO=1\nexec "$@"\n')
            executable(bindir / 'podman', '#!/usr/bin/python3\nimport json,os,sys\nopen(os.environ["TEST_LOG"],"w").write(json.dumps({"args":sys.argv[1:],"sudo":os.getenv("TEST_VIA_SUDO")}))\n')
            rpm = base / 'greeter package.rpm'
            rpm.touch()
            env = dict(os.environ, PATH=str(bindir) + ':' + os.environ['PATH'], TEST_LOG=str(base / 'log'))
            result = subprocess.run([str(ROOT / 'build.sh'), '--output-dir', str(base / 'output files'), '--cache-dir', str(base / 'cache files'), '--regreet-rpm', str(rpm)], env=env)
            self.assertEqual(result.returncode, 0)
            invocation = json.loads((base / 'log').read_text())
            self.assertIn('--privileged', invocation['args'])
            self.assertIn('--rm', invocation['args'])
            self.assertIn(['-v', '/var/tmp'], [invocation['args'][i:i+2] for i in range(len(invocation['args']) - 1)])
            self.assertIn(str(ROOT) + ':/src:ro', invocation['args'])
            self.assertIn(str(rpm) + ':/input/regreet.rpm:ro', invocation['args'])
            self.assertIn('registry.fedoraproject.org/fedora:45', invocation['args'])
            self.assertEqual(invocation['args'][-3:], ['/out', '/cache', '/input/regreet.rpm'])
            if os.geteuid() != 0:
                self.assertEqual(invocation['sudo'], '1')


if __name__ == '__main__':
    unittest.main()
