# Fujidora

Fujidora is a personal Fedora 45 gaming remix built with KIWI-ng. It uses KDE Plasma on Wayland, bundled Monochrome/Kora Grey assets, JetBrains Mono and the GTK [Miraficus ReGreet fork](https://github.com/miraficus/ReGreet). The installer is Fedora's Anaconda WebUI.

This is experimental software for personal use. A successful image build does not replace a VM installation test.

## Build on your PC

On Fedora, install Podman once, clone this repository and check out the repository:

```bash
sudo dnf install git podman
git clone https://github.com/miraficus/fujidora-os.git
cd fujidora-os
git switch main
./build.sh
```

The script starts a **rootful privileged Fedora 45 container**, because KIWI needs mounts and loop devices. It asks for sudo when necessary. Build tools are installed inside that container. Your checkout is mounted read-only. Use a trusted checkout; this is a system image build, not a sandbox for untrusted code.

The result is in `out/`: an ISO, its `.iso.sha256`, timestamped logs and an input manifest. Intermediate image trees live inside the temporary container and disappear when it exits. You need substantial free disk space in Podman's rootful storage as well as room for the ISO; start with at least 40 GiB free and allow more as the image grows.

Options:

```bash
./build.sh --output-dir "$HOME/Stažené/Fujidora" --cache-dir "$HOME/.cache/fujidora-build"
./build.sh --regreet-rpm "$HOME/Stažené/regreet-miraficus-0.5.0-1.fc45.x86_64.rpm"
```

The optional RPM must be the GTK `regreet-miraficus` package for Fedora 45 x86_64. Download and unpack it from the ReGreet repository's Fedora RPM workflow first. This avoids compiling the greeter. Without it, the script builds the GTK commit pinned in `build.env`, verifies the checkout and caches the resulting RPM. Changing the pin rebuilds the package. The Qt branch is not used.

`.build-cache/` stores the greeter RPM and DNF/KIWI downloads between builds. The cache and files are created by root inside the container; removing the whole cache may require sudo. Parallel builds sharing a cache are rejected. `out/` and `.build-cache/` are excluded from git. A new build can replace an ISO of the same version in the output directory, so copy aside images you want to keep.

Local and GitHub builds both call `scripts/build-image.sh`. The script stages the KIWI description, creates a temporary RPM repository for ReGreet, checks local assets and XML, builds the image, pads it and calculates its final SHA256. The temporary RPM repository is not configured in the installed system. ReGreet updates are made by rebuilding the image or installing a newer RPM; there is no remote ReGreet update repository yet.

Direct `kiwi-ng system build --description .` is insufficient because it does not prepare the local ReGreet RPM repository. Use the wrapper. The lower-level `scripts/build-image.sh OUTPUT CACHE [RPM]` is intended for the Fedora 45 container and Actions.

## GitHub Actions fallback

Both workflows remain available through **Run workflow**; select the branch you want to test. Download the `Fujidora-Live-ISO` artifact and extract the ISO before writing it to a USB drive. The `.iso.sha256` applies to the extracted ISO.

`Build Fujidora F45 Artifact` is manual. `Build Fujidora F45 ISO` is manual or triggered by `v*` tags; it uploads an artifact and additionally publishes an ISO/checksum release only for a tag. A manual run on a branch does not create a release. Tags trigger one build, not two. Logs are retained even if a build fails.

## Live system and Anaconda

The image uses KIWI's `dmsquash` mode with Fedora's `dracut-live`, as used by Fedora's own KIWI live images. The base image can be detected by Anaconda through `/run/rootfsbase` or the dracut live-base device. The ISO includes UEFI boot components as well as the BIOS GRUB packages; both boot paths still need full-image tests after this migration.

Anaconda WebUI (`anaconda-live`, `anaconda-webui`, `anaconda-install-env-deps`) replaces Calamares. The official `/usr/bin/liveinst` handles Polkit and Wayland. Firefox is included for the installer WebUI; it does not replace the bundled Floorp Flatpak. The menu entry and live-only KDE autostart open the installer, but never choose a disk or confirm installation automatically. The installer asks for the account and password for the installed system.

`liveuser` with password `live` is created **at live boot**, after the immutable installation base is mounted. It belongs to `wheel` and inherits `/etc/skel`. It is not baked into the base filesystem that Anaconda copies to disk. A systemd generator supplies live-only Plasma autologin and SSH; installed-system boots receive neither override. The generated greetd TOML is labelled from `/etc/greetd/config.toml` before greetd starts, preserving SELinux enforcing.

## Kernels and EAC v2

The image includes the usual `kernel-cachyos` from the Fedora 45 COPR and the official Fedora `kernel`, including modules. The ordinary CachyOS variant currently requires an x86-64-v3 CPU. Anaconda discovers the versioned `/boot/vmlinuz-*` files and generates the installed-system boot entries for both. The post-install snippet keeps the GRUB menu visible and selects CachyOS by default, or the signed Fedora kernel if Secure Boot is detected as enabled. KIWI chooses the newest installed kernel for the live ISO itself; it does not promise a separate live menu entry for each RPM kernel family.

The stock Fedora kernel is a signed alternative for compatibility and further EAC v2 testing. It is **not** presented as confirmed Fortnite support. The Fedora CachyOS COPR's ordinary kernel is unsigned and is not the CachyOS/Arch `linux-cachyos-eac` package. See [the EAC notes](docs/eac.md) for what is still required. No Secure Boot keys are enrolled or changed by the build or installer, and no validation is disabled.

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

## ISO finalization and VM testing

The common build script runs `scripts/pad-iso.py` to ensure 300 KiB of readable space beyond the ISO9660 volume and calculate the final checksum. This fixes the earlier GRUB end-of-disc read corruption/triple fault. The operation is idempotent and rejects a truncated image. Do not remove it when changing the build process.

Create a disposable installation disk **once**:

```bash
qemu-img create -f qcow2 fujidora-test.qcow2 64G
qemu-system-x86_64 -enable-kvm -cpu host -m 8192 -smp 4 -boot d \
  -cdrom out/fujidora.x86_64-1.0.0.iso \
  -drive file=fujidora-test.qcow2,format=qcow2,if=virtio \
  -no-reboot -no-shutdown
```

Verify live startup, automatic Anaconda WebUI startup, account creation and disk installation. Remove the CD-ROM when testing the installed system. Confirm that your new account works, `liveuser` is absent and both kernels have boot entries. Test UEFI separately with OVMF. A BIOS/QEMU boot test alone cannot establish Secure Boot or EAC compatibility.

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
