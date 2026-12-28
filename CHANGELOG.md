# Changelog

Development history of Fujidora. These entries describe repository changes, not published or fully validated ISO releases. Current implementation details and test limits are in [docs/development.md](docs/development.md).

## Unreleased

### Login and game session

- Add a `Steam Game Mode` Wayland session entry and launcher using the already included Gamescope and Steam packages. The session runs Steam Big Picture on Gamescope's DRM backend and saves output in `~/.local/state/fujidora/steam-session.log`.
- Move the ReGreet command into a launcher that selects the Breeze cursor theme and requests software cursors only when a VM is detected. This targets the reported rotated/misaligned greeter cursor without changing desktop/game-session cursor settings.
- The VM cursor workaround and the standalone game session still require a real login test; the game session does not claim all SteamOS device-management features.
- The user confirmed audible playback through QEMU's virtual HDA output after the PipeWire repair.

### Keyboard default

- Set Plasma's `Keyboard/NumLock=0` in the skel `kcminputrc`, enabling Num Lock when new live and installed users start Plasma. Existing accounts can apply the same preference with `kwriteconfig6`.
- The user confirmed ordinary Steam startup after the PipeWire repair. QEMU now exposes an ALSA analog output; audible playback still needs confirmation.

### Audio server

- Include the main `pipewire` RPM explicitly alongside WirePlumber, PipeWire ALSA and PulseAudio compatibility. The VM reported `pipewire.service` missing; the core package was absent from the explicit package list.
- Enable the PipeWire and PulseAudio user sockets plus WirePlumber globally in the image so live and installed accounts receive the same audio service defaults.
- Include `pulseaudio-utils` (`pactl`) and `util-linux-script` (`script`) for audio diagnosis and terminal logging.
- Steam's core dumps identify SIGSEGV in runtime `libpulsecommon-16.1.so`. It starts with `PULSE_RUNTIME_PATH=/nonexistent`; normal startup after installing the missing server still needs verification. No audio-disabling environment override is made permanent.

### Installed system cleanup and tools

- Add an Anaconda target-only post-install script to remove installed Anaconda packages and its Firefox runtime, keeping shared dependencies and disabling repositories for the removal transaction. Remove Fujidora's installer launcher files from the target as well; retain the installer on the live ISO.
- Include `hostname` and `net-tools` for the requested `hostname` and `ifconfig` commands.
- The user completed an installation to a virtual disk. Steam eventually opened and started its client updates; the reported slow initial start does not yet establish a recurring launch issue.
- Cleanup checks use mocked RPM/DNF commands; an actual installation from the next ISO is still needed to verify the removal transaction.

### Installer appearance

- Request the built-in Anaconda WebUI dark color scheme through its dedicated live Firefox profile. Append one preference to the vendor profile rather than replacing it.
- Preserve Fedora's branding, translations and default font/fallback configuration. No custom font or contrast-reducing CSS overrides are applied.
- The user confirmed Anaconda opens after importing the existing Wayland display environment. The dark appearance still needs a VM check.

### Live session

- Disable automatic screen locking, locking after resume and locking at login only for the runtime-created `liveuser` profile. Keep installed-user defaults in `/etc/skel` unchanged.
- Register the current graphical display in the user's systemd environment before calling Fedora's `liveinst`. The reported Anaconda WebUI 90 error fell back to a missing root Wayland socket; this integration change still requires a VM retest.

### Desktop defaults

- Disable Monochrome Kvantum window translucency, window opacity reduction and transparent Dolphin views.
- Include `plasma-systemmonitor` and set Floorp as the default HTTP/HTTPS/HTML browser. Hide Firefox's user-facing launcher while retaining the native Firefox runtime used by Anaconda WebUI.
- Replace default Firefox task-manager pins with Floorp through a one-time Plasma update.
- Save live installer autostart output to `~/.cache/fujidora/installer-autostart.log`. The reported failure after password entry is still under investigation; a runtime log is required before claiming a fix.

### Live desktop fixes

- Create a Polkit installer-only exception at live boot for local `liveuser` sessions. Do not copy the active rule into the installation base; keep authentication for other users, remote sessions and other privileged actions.
- Use Conky's desktop layer-shell role while retaining `top_left` alignment and 30-pixel margins. This addresses the reported centered widget; the position still needs confirmation in Plasma.
- The first local build now completes and produces the padded ISO and SHA256. The user confirmed live Plasma starts; full installation and UEFI/Secure Boot remain unverified.

### Build fix

- Place the local Podman build workspace on an anonymous disk-backed `/var/tmp` volume. The supplied build log passed RPM installation but failed copying the root overlay because the container filesystem rejected `security.selinux` extended attributes (`rsync` exit 23).
- Keep SELinux attributes and existing package/cache behavior; remove the temporary volume with the container. Wrapper tests pass; a full Fedora host rebuild is still required.

### Documentation

- Restore the original Monochrome Collection, Monochrome KDE Theme and Kora Grey Icon Pack links in README.
- Keep README focused on the project, included applications, appearance and a short build quickstart using `main`.
- Move detailed build instructions to [docs/build.md](docs/build.md), and implementation/troubleshooting notes to [docs/development.md](docs/development.md).
- Add this changelog so future change summaries do not replace the README or its upstream references.
- Record the supplied Fedora 45 host repository comparison and the outstanding full-build/installation tests.

## 2026-12-28

### Fixed

- Declare trusted RPM signing keys before KIWI bootstrap, addressing `Public key ... is not installed` and `GPG check FAILED` in the first local Fedora 45 build.
- Explicitly select release version 45 and enable RPM package signature verification.
- Sign only a temporary copy of the locally built or supplied ReGreet RPM and provide its public certificate to KIWI. Preserve cached/input RPMs and remove disposable private signing material after use.

### Validation

- Eleven offline/rootless tests, KIWI XML schemas, shell syntax and asset checks pass.
- The real RPM signing integration test is supplied, but could not complete in the agent's socket-restricted environment. The full image still needs a successful rebuild and runtime test.

## 2026-12-27

### Changed

- Move the Fedora base, package repositories and build containers from Fedora 44 to Fedora 45.
- Replace Calamares with Anaconda WebUI and Fedora's `liveinst` launcher.
- Use dracut-live/dmsquash for the live installation source and include UEFI boot components.
- Create `liveuser` at live boot, keeping the test account and password out of the installation base.
- Replace the dead ReGreet COPR with the pinned GTK Miraficus fork; accept a prebuilt Fedora 45 ReGreet RPM as an alternative to compilation.

### Added

- Local `build.sh` through rootful Podman, sharing the build backend with GitHub Actions.
- Reusable package/ReGreet cache, timestamped build logs and input manifests.
- Official Fedora kernel as a backup alongside the primary CachyOS kernel.
- EAC/Secure Boot research notes, without claiming verified Fortnite compatibility.

## 2026-10-22

### Fixed

- Add 300 KiB of ISO end padding to prevent the reproduced BIOS GRUB kernel-read corruption and triple fault; write the final ISO SHA256.
- Label the generated greetd configuration for SELinux and set the bundled Fuji wallpaper in Plasma.
- Configure Kitty as the default terminal and Czech as the Plasma keyboard layout.

### Added

- Installer autostart restricted to the live session.
- ProtonDB and Are We Anti-Cheat Yet? application-menu links.
- JetBrains Mono defaults for the six KDE font roles.

## 2026-10-21

### Added and fixed

- Correct KIWI XML structure and the VSCodium RPM repository URL.
- Add missing PAM session integration, Czech locale data, live autologin and live-only SSH support.
- Supply Discover backends, Flathub, Kvantum and Aurorae.
- Bundle editable Monochrome components with their attribution/license files and place user configurations in `/etc/skel/.config`.
- Configure native Wayland Conky and add Flatseal, Okular and the Fujidora application-launcher icon.
