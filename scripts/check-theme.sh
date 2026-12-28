#!/bin/bash
set -euo pipefail

# Motivy jsou verzované přímo zde; sestavení nic nestahuje ani nepřepisuje.
overlay_dir=${1:-root}
required_files=(
    usr/share/backgrounds/fuji/default/fuji.jpg
    usr/share/icons/hicolor/scalable/apps/fujidora.svg
    usr/share/color-schemes/Monochrome.colors
    usr/share/plasma/look-and-feel/Monochrome/metadata.json
    usr/share/plasma/desktoptheme/Monochrome/metadata.json
    usr/share/aurorae/themes/Monochrome/metadata.json
    usr/share/aurorae/themes/Monochrome/decoration.svg
    etc/skel/.config/Kvantum/Monochrome/Monochrome.kvconfig
    etc/skel/.config/Kvantum/Monochrome/Monochrome.svg
    etc/skel/.config/conky/conky.conf
    etc/skel/.config/kitty/kitty.conf
    etc/skel/.config/kxkbrc
    etc/skel/.config/kcminputrc
    usr/share/fujidora/anaconda-dark-user.js
    etc/anaconda/conf.d/90-fujidora.conf
    usr/share/anaconda/post-scripts/90-fujidora-kernel.ks
    usr/share/anaconda/post-scripts/95-fujidora-live-cleanup.ks
    usr/local/bin/fujidora-greeter
    usr/local/bin/fujidora-steam-session
    usr/share/wayland-sessions/fujidora-steam.desktop
    etc/greetd/regreet.css
    usr/lib/systemd/system/fujidora-live-setup.service
    usr/local/libexec/fujidora-live-setup
    etc/skel/.config/autostart/fujidora-live-installer.desktop
    usr/local/bin/fujidora-live-installer
    usr/local/bin/fujidora-installer
    usr/local/share/applications/fujidora-installer.desktop
    usr/share/applications/fujidora-protondb.desktop
    usr/share/applications/fujidora-anticheat.desktop
)
for relative_path in "${required_files[@]}"; do
    if [[ ! -s "$overlay_dir/$relative_path" ]]; then
        echo "Chybí součást motivu nebo konfigurace: $overlay_dir/$relative_path" >&2
        exit 1
    fi
done
for helper in bin/fujidora-greeter bin/fujidora-steam-session bin/fujidora-live-installer bin/fujidora-installer libexec/fujidora-live-setup; do
    if [[ ! -x "$overlay_dir/usr/local/$helper" ]]; then
        echo "Pomocný spouštěč není spustitelný: $helper" >&2
        exit 1
    fi
done
echo "Lokální součásti Monochrome, Conky a Kitty jsou připravené."
