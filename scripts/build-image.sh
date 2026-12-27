#!/bin/bash
# Společný build uvnitř Fedory 45: volá jej build.sh i GitHub Actions.
set -euo pipefail
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../build.env
source "$source_dir/build.env"
[[ $# -ge 1 && $# -le 3 ]] || { echo 'Použití: build-image.sh VÝSTUP [CACHE [REGREET_RPM]]' >&2; exit 2; }
output_dir=$(realpath -m -- "$1")
cache_dir=$(realpath -m -- "${2:-/var/cache/fujidora}")
supplied_rpm=${3:-}
((EUID == 0)) || { echo 'KIWI build vyžaduje root uvnitř kontejneru.' >&2; exit 1; }
# shellcheck source=/dev/null
source /etc/os-release
[[ "$ID" == fedora && "$VERSION_ID" == "$FEDORA_RELEASE" && $(uname -m) == x86_64 ]] || {
    echo "Použij kontejner Fedora $FEDORA_RELEASE x86_64 přes ./build.sh." >&2; exit 1;
}
mkdir -p -- "$output_dir" "$cache_dir"
command -v flock >/dev/null || dnf -y install util-linux-core
exec 9>"$cache_dir/build.lock"
flock -n 9 || { echo 'Tuto cache právě používá jiný build.' >&2; exit 1; }
build_id=$(date -u +%Y%m%dT%H%M%SZ)-$$
exec > >(tee "$output_dir/$build_id-build.log") 2>&1
work_dir=$(mktemp -d /var/tmp/fujidora-build.XXXXXXXX)
echo "Pracovní adresář: $work_dir"
# Dočasný root i staging zaniknou s kontejnerem; při nativním běhu je nemažeme automaticky.
dnf --setopt=cachedir="$cache_dir/dnf" --setopt=keepcache=True -y install \
    kiwi kiwi-systemdeps python3-kiwi git dnf-plugins-core createrepo_c \
    e2fsprogs btrfs-progs dosfstools xfsprogs squashfs-tools xorriso genisoimage python3 \
    distribution-gpg-keys distribution-gpg-keys-copr gnupg2 rpm-sign gawk

rpm_cache="$cache_dir/regreet/$REGREET_COMMIT"
mkdir -p "$rpm_cache" "$work_dir/rpms" "$work_dir/description"
if [[ -n "$supplied_rpm" ]]; then
    rpm_file=$(realpath -e -- "$supplied_rpm")
else
    rpm_file="$rpm_cache/regreet-miraficus.rpm"
    if [[ ! -s "$rpm_file" ]]; then
        dnf --setopt=cachedir="$cache_dir/dnf" --setopt=keepcache=True -y install \
            rpm-build tar gzip gcc rust cargo gtk4-devel gettext gettext-devel \
            pkgconf-pkg-config glycin-devel glycin-gtk4-devel
        git init "$work_dir/regreet"
        git -C "$work_dir/regreet" remote add origin "$REGREET_REPOSITORY"
        git -C "$work_dir/regreet" fetch --depth 1 origin "$REGREET_COMMIT"
        git -C "$work_dir/regreet" checkout --detach FETCH_HEAD
        [[ $(git -C "$work_dir/regreet" rev-parse HEAD) == "$REGREET_COMMIT" ]]
        spec="$work_dir/regreet/packaging/regreet-miraficus.spec"
        version=$(rpmspec -q --srpm --qf '%{VERSION}' "$spec")
        topdir="$work_dir/rpmbuild"
        mkdir -p "$topdir"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
        git -C "$work_dir/regreet" archive --format=tar.gz --prefix="ReGreet-$version/" HEAD \
            > "$topdir/SOURCES/ReGreet-$version.tar.gz"
        rpmbuild -bb "$spec" --define "_topdir $topdir" \
            --define "build_release 1.fujidora.${REGREET_COMMIT:0:12}"
        packages=("$topdir"/RPMS/x86_64/regreet-miraficus-*.rpm)
        [[ ${#packages[@]} == 1 && -s "${packages[0]}" ]]
        cp -- "${packages[0]}" "$rpm_file.tmp"
        mv -- "$rpm_file.tmp" "$rpm_file"
    fi
fi
[[ $(rpm -qp --qf '%{NAME}' "$rpm_file") == regreet-miraficus ]]
[[ $(rpm -qp --qf '%{ARCH}' "$rpm_file") == x86_64 ]]
[[ $(rpm -qp --qf '%{RELEASE}' "$rpm_file") == *.fc45 ]]
# Podepisuje se jen pracovní kopie. RPM v cache nebo dodané uživatelem se nemění.
bash "$source_dir/scripts/sign-local-rpm.sh" "$rpm_file" \
    "$work_dir/rpms/regreet-miraficus.rpm" "$work_dir/rpms/RPM-GPG-KEY-fujidora-local.asc"
createrepo_c "$work_dir/rpms"
cp -a -- "$source_dir/config.xml" "$source_dir/config.sh" "$source_dir/root" "$work_dir/description/"
python3 "$source_dir/scripts/prepare-description.py" "$work_dir/description/config.xml" "$work_dir/rpms"
bash "$source_dir/scripts/check-theme.sh" "$work_dir/description/root"
kiwi-ng --debug image info --description "$work_dir/description" --print-xml
kiwi-ng --debug --shared-cache-dir "$cache_dir/kiwi" \
    --logfile "$output_dir/$build_id-kiwi.log" system build \
    --description "$work_dir/description" --target-dir "$work_dir/result"
shopt -s nullglob
images=("$work_dir/result/"*.iso)
((${#images[@]} > 0)) || { echo 'KIWI nevytvořilo žádné ISO.' >&2; exit 1; }
python3 "$source_dir/scripts/pad-iso.py" "${images[@]}"
# ISO publikovat až s odpovídajícím kontrolním součtem.
for image in "${images[@]}"; do
    cp -- "$image" "$image.sha256" "$output_dir/"
done
{
    printf 'fedora=%s\nconfigured_regreet_commit=%s\n' "$FEDORA_RELEASE" "$REGREET_COMMIT"
    if [[ -n "$supplied_rpm" ]]; then echo 'regreet_source=supplied-rpm'; else echo "regreet_source=$REGREET_REPOSITORY"; fi
    git -c safe.directory="$source_dir" -C "$source_dir" rev-parse HEAD
    sha256sum "$rpm_file" "$source_dir/config.xml" "$work_dir/rpms/RPM-GPG-KEY-fujidora-local.asc"
    kiwi-ng --version
} > "$output_dir/$build_id-inputs.txt"
echo "Hotovo: $output_dir (ISO, .sha256, logy a vstupy sestavení)"
