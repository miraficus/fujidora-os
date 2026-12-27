#!/bin/bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=build.env
source "$repo_dir/build.env"
output_dir="$repo_dir/out"
cache_dir="$repo_dir/.build-cache"
regreet_rpm=
usage() {
    cat <<'EOF'
Použití: ./build.sh [--output-dir ADRESÁŘ] [--cache-dir ADRESÁŘ] [--regreet-rpm SOUBOR]

Sestaví Fujidoru v privilegovaném Podman kontejneru Fedora 45.
Výchozí výstup: ./out (ISO, SHA256, log a manifest).
Výchozí cache: ./.build-cache (ReGreet RPM a stažené balíčky KIWI).
Volitelně použije již sestavené Fedora 45 RPM regreet-miraficus místo kompilace.
Na hostiteli je potřeba Podman: sudo dnf install podman
EOF
}
while (($#)); do
    case "$1" in
        --output-dir|--cache-dir|--regreet-rpm)
            (($# >= 2)) || { usage >&2; exit 2; }
            case "$1" in
                --output-dir) output_dir=$2 ;;
                --cache-dir) cache_dir=$2 ;;
                --regreet-rpm) regreet_rpm=$2 ;;
            esac
            shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Neznámý argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done
[[ $(uname -m) == x86_64 ]] || { echo 'Build je určen pro x86_64.' >&2; exit 1; }
command -v podman >/dev/null || { echo 'Nainstaluj Podman: sudo dnf install podman' >&2; exit 1; }
output_dir=$(realpath -m -- "$output_dir")
cache_dir=$(realpath -m -- "$cache_dir")
[[ "$output_dir" != "$cache_dir" ]] || { echo 'Výstup a cache musí být různé adresáře.' >&2; exit 2; }
mkdir -p -- "$output_dir" "$cache_dir"
# KIWI potřebuje skutečný root, loop zařízení a mount; rootless Podman nestačí.
podman_cmd=(podman)
if ((EUID != 0)); then podman_cmd=(sudo podman); fi
# KIWI kopíruje SELinux xattrs; overlay rootfs je nemusí podporovat.
# Anonymní diskový svazek se odstraní s kontejnerem díky --rm.
mounts=(-v /var/tmp -v "$repo_dir:/src:ro" -v "$output_dir:/out" -v "$cache_dir:/cache")
args=(/out /cache)
if [[ -n "$regreet_rpm" ]]; then
    regreet_rpm=$(realpath -e -- "$regreet_rpm")
    [[ -f "$regreet_rpm" ]] || { echo 'RPM není běžný soubor.' >&2; exit 2; }
    mounts+=(-v "$regreet_rpm:/input/regreet.rpm:ro")
    args+=(/input/regreet.rpm)
fi
exec "${podman_cmd[@]}" run --rm --privileged --security-opt label=disable \
    "${mounts[@]}" -w /src "registry.fedoraproject.org/fedora:$FEDORA_RELEASE" \
    bash /src/scripts/build-image.sh "${args[@]}"
