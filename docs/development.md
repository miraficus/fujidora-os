# Fujidora development notes

[Back to README](../README.md) · [Build guide](build.md) · [Changelog](../CHANGELOG.md)

This file describes implementation details and current validation limits. User-facing features and upstream theme links belong in the README; dated changes belong in CHANGELOG.md.

## Live system and Anaconda

The image uses KIWI's `dmsquash` mode with Fedora's `dracut-live`, as used by Fedora's own KIWI live images. The base image can be detected by Anaconda through `/run/rootfsbase` or the dracut live-base device. The ISO includes UEFI boot components as well as the BIOS GRUB packages; both boot paths still need full-image tests after this migration.

Anaconda WebUI (`anaconda-live`, `anaconda-webui`, `anaconda-install-env-deps`) replaces Calamares. The official `/usr/bin/liveinst` handles Polkit and Wayland. Firefox is included on the live ISO for the installer WebUI; it does not replace the bundled Floorp Flatpak. The target-only cleanup hook removes Anaconda and Firefox after copying the image to disk. The menu entry and live-only KDE autostart open the installer, but never choose a disk or confirm installation automatically. The installer asks for the account and password for the installed system.

`liveuser` with password `live` is created **at live boot**, after the immutable installation base is mounted. It belongs to `wheel` and inherits `/etc/skel`. It is not baked into the base filesystem that Anaconda copies to disk. A systemd generator supplies live-only Plasma autologin and SSH; installed-system boots receive neither override. The generated greetd TOML is labelled from `/etc/greetd/config.toml` before greetd starts, preserving SELinux enforcing.

## Kernels and EAC v2

The image includes the usual `kernel-cachyos` from the Fedora 45 COPR and the official Fedora `kernel`, including modules. The ordinary CachyOS variant currently requires an x86-64-v3 CPU. Anaconda discovers the versioned `/boot/vmlinuz-*` files and generates the installed-system boot entries for both. The post-install snippet keeps the GRUB menu visible and selects CachyOS by default, or the signed Fedora kernel if Secure Boot is detected as enabled. KIWI chooses the newest installed kernel for the live ISO itself; it does not promise a separate live menu entry for each RPM kernel family.

The stock Fedora kernel is a signed alternative for compatibility and further EAC v2 testing. It is **not** presented as confirmed Fortnite support. The Fedora CachyOS COPR's ordinary kernel is unsigned and is not the CachyOS/Arch `linux-cachyos-eac` package. See [the EAC notes](eac.md) for what is still required. No Secure Boot keys are enrolled or changed by the build or installer, and no validation is disabled.

## Desktop assets

Theme assets are versioned here, not downloaded during a build. Edit them directly.

| Component | Repository path |
| --- | --- |
| Global theme | `root/usr/share/plasma/look-and-feel/Monochrome/` |
| Plasma theme | `root/usr/share/plasma/desktoptheme/Monochrome/` |
| Colors | `root/usr/share/color-schemes/Monochrome.colors` |
| Window decorations | `root/usr/share/aurorae/themes/` |
| Kvantum | `root/etc/skel/.config/Kvantum/` |
| Conky | `root/etc/skel/.config/conky/conky.conf` |
| Kitty | `root/etc/skel/.config/kitty/kitty.conf` |
| Czech Plasma keyboard | `root/etc/skel/.config/kxkbrc` |
| Fuji wallpaper | `root/usr/share/backgrounds/fuji/default/fuji.jpg` |
| GTK greeter | `root/etc/greetd/regreet.toml`, `regreet.css` |
| Anaconda defaults | `root/etc/anaconda/conf.d/90-fujidora.conf` |

Monochrome originates from [pwyde/monochrome-kde](https://github.com/pwyde/monochrome-kde); the bundled Plasma component comes from `1c9983e8d1384ec2d9ff0fac59c5265fc74d0e6b` with license/authorship files. The greeter TOML/CSS examples come from the pinned Miraficus ReGreet GTK source and use the same local wallpaper.

KDE uses Kitty as the terminal and JetBrains Mono for all six font roles (10 pt, small text 8 pt). The Games menu includes ProtonDB and Are We Anti-Cheat Yet? links. One-time Plasma updates set the Fujidora menu icon and Fuji wallpaper while preserving later user choices. Conky uses its native Wayland output.

Native applications include Steam, Lutris, Flatseal, Okular, VSCodium and the usual KDE utilities. System Flatpaks include Heroic, Discord, Prism Launcher, Protontricks, Floorp and ProtonUp-Qt, with Flathub configured. Gear Lever and Bottles remain excluded.

## Fast checks

Run `python3 -m unittest discover -s tests -v`, `bash scripts/check-theme.sh` and `bash -n build.sh scripts/build-image.sh config.sh`. The unit checks need no root, network or VM. The full KIWI XML validation also runs inside the builder after the local RPM repository is prepared.

## RPM signature verification

The image explicitly uses releasever 45 and verifies RPM package signatures. Fedora, RPM Fusion and the configured COPR keys come from the builder's `distribution-gpg-keys` / `distribution-gpg-keys-copr` packages. Each repository declares its signing certificate, which KIWI imports into the new image RPM database **before bootstrap**, even though the target root has no installed packages yet. VSCodium uses the key URL published in its installation instructions. These are OpenPGP keys for package verification, separate from Secure Boot/MOK certificates.

The local ReGreet RPM is copied and signed with a disposable build-only OpenPGP key before repository metadata is created. KIWI receives its public certificate and signature verification stays enabled. The original cached or supplied RPM is unchanged. The private key is destroyed when the signing helper exits; it is not saved in the cache, image, logs or repository. No personal signing key is needed. A signature made during this build expresses trust in the locally supplied/built input; it is not independent verification of an unsigned third-party RPM's origin.

The build log error `Public key ... is not installed` followed by `GPG check FAILED` means the target RPM database lacks the required package signing key. Installing keys or changing repositories on the host alone does not configure the clean image root. After updating the build scripts, retry with the same cache; a previously built ReGreet RPM can be reused.

To inspect the host Fedora repositories:

```bash
cat /etc/os-release
rpm -E %fedora
dnf5 repo list --all
dnf5 repo info --all
```

Fedora 45 can read repository files from `/usr/share/dnf5/repos.d/` as well as local overrides in `/etc/yum.repos.d/`. `repo info` displays effective URLs, keys and the source file. To share the details, use `dnf5 repo info --all > ~/fujidora-host-repos.txt`. The image's actual inputs remain the repositories in `config.xml` plus the temporary ReGreet repository.

For an RPM-tooling integration check, `bash tests/test-rpm-signing.sh` builds a tiny fixture, signs its working copy, verifies the signature in an isolated RPM database, and checks that altered payloads are rejected. It needs rpmbuild, rpmsign, rpmkeys and GnuPG; no root or network is needed.

## Validation status

- The earlier Fedora 44 ISO boot and Plasma desktop were confirmed in a user VM. Its BIOS boot failure was reproduced and corrected with ISO end padding.
- The first Fedora 45 local build compiled the pinned GTK ReGreet RPM and reached KIWI bootstrap, then stopped because package signing keys were missing. PR #2, now merged into `main`, adds pre-bootstrap trust keys and signs the local RPM copy. A complete retry has not yet been reported successful.
- Eleven offline/rootless tests, original/staged KIWI XML schemas, shell syntax and asset checks passed for that fix. The real signing integration test could not finish in the agent environment because gpg-agent was denied Unix socket creation. This is a limitation of that environment; the Podman builder verifies the signed RPM before starting KIWI.
- A complete Fedora 45 image boot, Anaconda disk installation, the installed-system kernel entries, Secure Boot and EAC compatibility still need runtime verification. Including a package or passing a schema check is not evidence that these work end to end.

## Host repository comparison (2026-12-28)

The supplied host inventory identifies Fedora 45. Its enabled CachyOS repository uses the same Fedora 45 URL as `config.xml`. The old mystical-devil ReGreet repository is disabled on the host and absent from Fujidora's build description. RPM Fusion Steam is disabled on the host but explicitly configured for the image's Steam package. Host enabled/disabled states are not copied into the container or the clean KIWI image root.


## Live installer authorization and Conky placement

The live boot setup copies `/usr/share/fujidora/10-fujidora-live-installer.rules` into `/etc/polkit-1/rules.d/` and restores its SELinux label. It permits only `org.fedoraproject.pkexec.liveinst` for local `liveuser` sessions. The installed base contains the inert source file, not the active rule. Existing live boot flag guards prevent activation on an ordinary disk boot. Other privileged operations retain their existing policy.

The reported live ISO uses Conky 1.24.2. In that version `own_window_type = 'normal'` selects a compositor-positioned xdg-shell window. The configuration now selects `desktop`, retaining `alignment = 'top_left'` and 30-pixel gaps. Newer-only options such as `own_window_namespace` are deliberately omitted. The resulting appearance must still be checked in the VM.

Validation: `python3 -m unittest discover -s tests -v` and `node tests/test-live-installer-policy.js` pass. The latter checks action/user/local-session boundaries and that the active rule is absent from the source image root. These checks do not replace a real Polkit/Plasma runtime test.


## Opaque windows and preferred browser

The active Monochrome Kvantum configuration disables translucent windows, opacity reduction, blur and transparent Dolphin views. The bundled alternate theme variants remain available. Floorp is the default HTTP/HTTPS/HTML application through the user `mimeapps.list`. A user-local desktop override hides Firefox's launcher, while its RPM stays available to Anaconda WebUI. A one-time Plasma update replaces the initial Firefox panel pin without resetting unrelated launchers. `plasma-systemmonitor` is included explicitly.

Live installer autostart output is written to `${XDG_CACHE_HOME:-$HOME/.cache}/fujidora/installer-autostart.log`. For diagnosis in a graphical VM terminal, run `/usr/local/bin/fujidora-installer 2>&1 | tee /tmp/fujidora-installer.log`, then inspect `/tmp/anaconda.log`, `/tmp/program.log` and the current journal. Do not infer the cause of an installer exit from the authentication dialog alone. Fedora 45 currently ships Anaconda WebUI 90; opener subpackages present only in newer Fedora versions must not be added blindly.


## Live screen locking and installer session environment

The live boot setup writes `Autolock=false`, `LockOnResume=false` and `LockOnStart=false` in `liveuser`'s `kscreenlockerrc` through `runuser` and `kwriteconfig6`, before greetd starts Plasma. It does not change `/etc/skel`, so installation accounts keep ordinary lock defaults.

Anaconda WebUI 90 retrieves the existing graphical session from `systemctl --user show-environment` after privilege elevation. The Fujidora installer launcher now imports `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` and, when present, `DISPLAY` before invoking `/usr/bin/liveinst`. This addresses the missing-display environment path, but the screenshot alone does not establish why that environment was missing. The accessibility-bus `Permission denied` also needs a runtime journal/SELinux check if it persists. Do not create a synthetic root Wayland socket or weaken socket permissions as a workaround.


## Anaconda dark appearance

At image configuration time, `config.sh` appends `/usr/share/fujidora/anaconda-dark-user.js` to the vendor `/usr/share/anaconda/firefox-theme/live/user.js`. Anaconda WebUI 90 copies this dedicated profile for each live installer launch. The only preference sets `layout.css.prefers-color-scheme.content-override` to `0` (dark), allowing the existing WebUI dark-theme support to select its own colors. Fedora branding and all font/fallback settings remain unchanged; this does not change Floorp's profile or impose JetBrains Mono on the installer. The visual result requires a runtime check.


## Installed target cleanup

`95-fujidora-live-cleanup.ks` runs as an Anaconda `%post` in the installed target, after the kernel selection script. It queries installed RPM names, selects `anaconda`/`anaconda-*` and `firefox`, then runs DNF5 removal with all repositories disabled and `--no-autoremove`. Shared dependencies remain; the ISO's installation source is not modified. Fujidora's custom installer launcher, wrapper and skel autostart entry are removed from the target. An autostart entry already copied into a user's home remains inert because its `TryExec=/usr/bin/liveinst` is no longer available.

The image now includes `hostname` and `net-tools` explicitly. `hostnamectl` and `ip address` remain useful alternatives for host and network information. A successful first installation was reported, but the new target cleanup must still be checked in another installation. The unit test mocks RPM/DNF and confirms command selection and target file cleanup, not real package-solver behavior.


## PipeWire and Steam startup

The installed VM reported `pipewire.service` missing. The original package list named `pipewire-alsa`, `pipewire-pulseaudio` and `wireplumber`, but not the main `pipewire` package supplying `pipewire.service` and `pipewire.socket`. PipeWire is now explicit, and `config.sh` enables `pipewire.socket`, `pipewire-pulse.socket` and `wireplumber.service` with `systemctl --global` for future user sessions. `pulseaudio-utils` supplies `pactl`; `util-linux-script` supplies `script` for terminal recording.

The Steam failure is a SIGSEGV in runtime `libpulsecommon-16.1.so`, seen repeatedly with software, virgl and Venus rendering. The user confirmed startup with `PULSE_RUNTIME_PATH=/nonexistent`, isolating the audio initialization path; this workaround is not included in the image because it can disable sound. The missing audio-service package is fixed, but ordinary Steam startup still requires a user-side runtime retest. Service commands inside the graphical account use `systemctl --user` without sudo.

The QEMU tests separately confirmed OpenGL virgl and Vulkan Venus on the host's RX 9070 XT. These are VM launch settings, not a requirement to disable Steam GPU acceleration on installed hardware.


## Num Lock default

`/etc/skel/.config/kcminputrc` contains `[Keyboard]` / `NumLock=0`, which selects enabled Num Lock on Plasma startup. New live and installed accounts inherit it. Existing accounts can run `kwriteconfig6 --file kcminputrc --group Keyboard --key NumLock 0` and log out/in to apply the startup preference. Other mouse/keyboard settings and the separate Czech-layout configuration are not overwritten.


## ReGreet VM cursor and Steam Game Mode

The default greetd session invokes `/usr/local/bin/fujidora-greeter`. It keeps the Czech locale/layout and pinned GTK ReGreet configuration. On virtual machines detected by `systemd-detect-virt --vm`, it sets `WLR_NO_HARDWARE_CURSORS=1` for Cage's wlroots cursor rendering. Physical systems do not receive that override, and neither do the separately launched Plasma/Gamescope user sessions. The reported upside-down cursor/hit-position issue has not yet been retested with this workaround. If pointer movement itself remains offset, test a QEMU `-device qemu-xhci -device usb-tablet` absolute pointing device as a separate input check.

`/usr/share/wayland-sessions/fujidora-steam.desktop` advertises Steam Game Mode to ReGreet. The launcher exports a Gamescope Wayland desktop identity and executes `dbus-run-session -- gamescope --backend drm -e -- steam -gamepadui`, relying on the normal PipeWire audio services. It is intended for selection at login, after leaving Plasma; a second Steam instance in an existing desktop must be closed first. Output is written to `${XDG_STATE_HOME:-$HOME/.local/state}/fujidora/steam-session.log`. Exiting Steam is intended to end Gamescope and return to the greeter; session lifecycle and rendering require a VM/hardware test. This is a standalone Big Picture session, not a complete SteamOS services/quick-settings implementation.

The step-by-step [existing VM session test](test-sessions.md) copies just these files through SSH, without rebuilding an ISO.
