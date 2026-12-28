# Fujidora

**Fujidora** is my personal, custom Fedora 45 gaming distribution built with **KIWI-ng**, locally or through GitHub Actions.

It is tailored for my desktop PC and handheld devices such as the Lenovo Legion Go. The goal is a ready-to-use Fedora gaming environment with the **CachyOS kernel**, my preferred KDE appearance and preinstalled applications.

## Features

- **Base:** Fedora 45, with the regular CachyOS kernel as the primary kernel. The official Fedora kernel is included as a backup and for compatibility testing.
- **Desktop:** KDE Plasma on Wayland, with Monochrome, Kora Grey icons, Kvantum and the Fuji wallpaper.
- **Gaming session:** Steam Game Mode (standalone Gamescope + Steam Big Picture), selectable in ReGreet.
- **Audio:** PipeWire with WirePlumber, ALSA and PulseAudio application compatibility.
- **Login screen:** greetd with my [GTK ReGreet fork](https://github.com/miraficus/ReGreet). The experimental Qt version is not used.
- **Desktop defaults:** JetBrains Mono fonts, Kitty terminal, Czech keyboard layout and Conky.
- **Installer:** Fedora's Anaconda WebUI, opened automatically in the live session.
- **Applications:** native gaming tools and selected system-wide Flatpaks; Discover supports RPM packages and Flatpaks, with Flathub configured.
- **Gaming references:** ProtonDB and Are We Anti-Cheat Yet? links in the application menu.

## Included applications

| Category | Applications |
| --- | --- |
| Native gaming | Steam, Lutris, MangoHud, GameMode, gamescope |
| Gaming Flatpaks | Heroic Games Launcher, Prism Launcher, Protontricks, ProtonUp-Qt |
| Browser and communication | Floorp and Discord (Flatpak), Thunderbird |
| KDE applications | Dolphin, Discover, Gwenview, Okular, Ark, Spectacle, Kamoso, KCalc, KDE Connect, KolourPaint, Plasma System Monitor |
| Utilities | Kitty, Fastfetch, Conky, FileZilla, OpenRGB, Piper, GParted, htop, nano, VLC, qBittorrent, VSCodium |

The exact RPM list is in [`config.xml`](config.xml), and the Flatpak list is in [`config.sh`](config.sh). The HHD repository is configured, but HHD itself is not currently listed as an image package.

Floorp is the default browser for web links. The live ISO includes Firefox as the Anaconda WebUI runtime, with its application-menu entry hidden. Installation removes Anaconda and this Firefox runtime from the target system.

## Links

### Themes

These upstream links are kept as a reference for the components used in Fujidora:

- [Monochrome Collection](https://store.kde.org/c/1361201)
- [Monochrome KDE Theme](https://store.kde.org/p/2143824)
- [Kora Grey Icon Pack](https://store.kde.org/p/1256209)
- [Monochrome source repository](https://github.com/pwyde/monochrome-kde)

The theme files are stored directly in this repository so they can be edited without downloading them again during each build. [Desktop asset locations](docs/development.md#desktop-assets) lists the paths for Plasma, Aurorae, Kvantum, Conky, Kitty and the wallpaper.

### Related projects and gaming resources

- [Miraficus ReGreet — GTK fork](https://github.com/miraficus/ReGreet)
- [CachyOS kernels for Fedora](https://github.com/CachyOS/copr-linux-cachyos)
- [ProtonDB](https://www.protondb.com/)
- [Are We Anti-Cheat Yet?](https://areweanticheatyet.com/)

## Build locally

```bash
sudo dnf install git podman
git clone https://github.com/miraficus/fujidora-os.git
cd fujidora-os
./build.sh
```

The script builds in a rootful privileged Fedora 45 Podman container. The output ISO, SHA256 checksum and logs are saved in `out/`; downloads and the ReGreet RPM are cached in `.build-cache/`.

For an existing checkout on `main`:

```bash
git pull --ff-only
./build.sh
```

See the [build guide](docs/build.md) for output/cache options, using a prebuilt ReGreet RPM and testing in QEMU. GitHub Actions remains available as a fallback through **Run workflow** on `main`.

## Live session

The live account is `liveuser`, with password `live`. It is created only during a live-media boot. Anaconda asks for the account and password for the installed system.

## Status and documentation

🛠️ **Personal Use Only.** Fujidora is experimental software for my own hardware. Fedora 45 build and installation testing is still in progress.

CachyOS is the main kernel; the Fedora kernel is a fallback. Secure Boot and EAC v2 support are optional future compatibility work, not a confirmed feature of the current image.

- [Changelog](CHANGELOG.md) — dated changes and development history.
- [Build guide](docs/build.md) — local builds, Actions and VM testing.
- [Development notes](docs/development.md) — configuration, repositories, package signatures and validation status.
- [EAC and Secure Boot notes](docs/eac.md) — requirements and current limitations.
