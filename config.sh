#!/bin/bash
set -e

# Jeden aktivní správce přihlášení; live autologin doplňuje systemd generátor.
systemctl disable sddm.service
systemctl enable --force greetd.service
systemctl set-default graphical.target

# Uživatelský zvukový server musí být připravený pro každý nový účet.
# --global vytvoří výchozí vazby uživatelských jednotek v obrazu, nic nespouští.
systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service

# Anaconda vytváří BLS pro obě jádra; nabídku ponech viditelnou.
mkdir -p /etc/default
cat >> /etc/default/grub <<'EOF'
GRUB_ENABLE_BLSCFG=true
GRUB_DEFAULT=saved
GRUB_TIMEOUT=8
GRUB_DISABLE_SUBMENU=true
EOF

# Anaconda WebUI má vlastní profil Firefoxu; použij její vestavěný tmavý režim.
# Doplň jen barevnou preferenci do původního profilu, včetně původních písem.
anaconda_profile=/usr/share/anaconda/firefox-theme/live/user.js
if [[ ! -f "$anaconda_profile" ]]; then
    echo "Chybí live profil Anaconda WebUI: $anaconda_profile" >&2
    exit 1
fi
cat /usr/share/fujidora/anaconda-dark-user.js >> "$anaconda_profile"

# Obnova ikona keše pro předpřipravené ikony v /usr/share/icons
gtk-update-icon-cache /usr/share/icons/kora-grey || true

# --- NASTAVENÍ JAKO VÝCHOZÍ VZHLED PRO UŽIVATELE ---
mkdir -p /etc/skel/.config

cat << 'EOF' > /etc/skel/.config/kdeglobals
[General]
ColorScheme=Monochrome
font=JetBrains Mono,10,-1,5,50,0,0,0,0,0
fixed=JetBrains Mono,10,-1,5,50,0,0,0,1,0
smallestReadableFont=JetBrains Mono,8,-1,5,50,0,0,0,0,0
toolBarFont=JetBrains Mono,10,-1,5,50,0,0,0,0,0
menuFont=JetBrains Mono,10,-1,5,50,0,0,0,0,0
TerminalApplication=kitty
TerminalService=kitty.desktop
XftHintStyle=hintslight
XftSubPixel=rgb

[Icons]
Theme=kora-grey

[KDE]
LookAndFeelPackage=Monochrome
widgetStyle=kvantum

[WM]
activeFont=JetBrains Mono,10,-1,5,50,0,0,0,0,0
EOF

cat << 'EOF' > /etc/skel/.config/kservicerc
[ScreenMapping]
screenMapping=
EOF

cat << 'EOF' > /etc/skel/.config/kwinrc
[org.kde.kdecoration2]
library=org.kde.kwin.aurorae
theme=__aurorae__svg__Monochrome
EOF

cat << 'EOF' > /etc/skel/.config/plasmarc
[Theme]
name=Monochrome
EOF

mkdir -p /etc/skel/.config/Kvantum /etc/skel/.config/conky /etc/skel/.config/autostart
cat << 'EOF' > /etc/skel/.config/Kvantum/kvantum.kvconfig
[General]
theme=Monochrome
EOF

cat << 'EOF' > /etc/skel/.config/autostart/fujidora-conky.desktop
[Desktop Entry]
Type=Application
Name=Fujidora Conky
Exec=/usr/bin/conky --pause=10
TryExec=/usr/bin/conky
OnlyShowIn=KDE;
Terminal=false
EOF

# liveuser vytváří až fujidora-live-setup v zapisovatelné live vrstvě.
# Instalační základ obsahuje pouze /etc/skel, nikoli testovací účet nebo heslo.
passwd -l root

# Nastavení systémového jazyka a klávesnice
echo "LANG=cs_CZ.UTF-8" > /etc/locale.conf
echo "KEYMAP=cz" > /etc/vconsole.conf

# Přidání Flathub repozitáře (pokud ještě není)
flatpak --system remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# Instalace vybraných Flatpak aplikací (například Steam, Heroic, Lutris atd.)
# Používá se přepínač --system pro instalaci pro všechny uživatele
flatpak install -y flathub com.heroicgameslauncher.hgl
flatpak install -y flathub com.discordapp.Discord
flatpak install -y flathub org.prismlauncher.PrismLauncher
flatpak install -y flathub com.github.Matoking.protontricks
flatpak install -y flathub one.ablaze.floorp
flatpak install -y flathub net.davidotek.pupgui2
