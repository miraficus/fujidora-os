# Chroot cílového systému; Anaconda před tím vytvoří BLS pro všechna přítomná jádra.
%post --erroronfail
set -eu
# Nenechat skrýt nabídku s druhým (Fedora) jádrem.
grub2-editenv /boot/grub2/grubenv unset menu_auto_hide
# Při Secure Bootu použít podepsanou Fedoru; běžný COPR CachyOS není podepsaný.
if LC_ALL=C mokutil --sb-state 2>/dev/null | grep -q 'SecureBoot enabled'; then
    fedora=$(find /boot -maxdepth 1 -name 'vmlinuz-*.fc45.x86_64' ! -name '*cachyos*' ! -name '*rescue*' -print | sort -V | tail -n 1)
    if [ -n "$fedora" ]; then grubby --set-default="$fedora"; fi
else
# Jinak CachyOS ponechat jako výchozí. Fedora zůstává další položkou BLS.
cachyos=$(find /boot -maxdepth 1 -name 'vmlinuz-*cachyos*' -print | sort -V | tail -n 1)
if [ -n "$cachyos" ]; then
    grubby --set-default="$cachyos"
fi
fi
%end
