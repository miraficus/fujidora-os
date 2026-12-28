# Runs in the installed target, after image copying and kernel configuration.
%post --interpreter=/bin/bash --erroronfail
set -euo pipefail

# Solve removals against the installed RPM database only. Keep shared dependencies.
packages=$(rpm -qa --qf '%{NAME}\n' | sort -u)
mapfile -t installer_packages < <(printf '%s\n' "$packages" | awk '/^anaconda($|-)/ || $0 == "firefox"')
if ((${#installer_packages[@]})); then
    dnf5 -y --disable-repo='*' remove --no-autoremove "${installer_packages[@]}"
fi

# These files belong to Fujidora's overlay rather than the installer RPMs.
rm -f -- /usr/local/share/applications/fujidora-installer.desktop \
    /etc/skel/.config/autostart/fujidora-live-installer.desktop \
    /usr/local/bin/fujidora-live-installer \
    /usr/local/bin/fujidora-installer
%end
