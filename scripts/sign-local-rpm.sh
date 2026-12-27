#!/bin/bash
# Podepsat pracovní kopii důvěryhodného lokálního RPM; nejde o podpis Secure Boot.
set -euo pipefail
[[ $# == 3 ]] || { echo 'Použití: sign-local-rpm.sh VSTUP_RPM VÝSTUP_RPM VEŘEJNÝ_KLÍČ' >&2; exit 2; }
input=$(realpath -e -- "$1")
output=$(realpath -m -- "$2")
public_key=$(realpath -m -- "$3")
[[ -f "$input" && "$input" != "$output" && "$output" != "$public_key" && "$input" != "$public_key" ]] || {
    echo 'Vstupní RPM a oba výstupy musí být různé soubory.' >&2; exit 2;
}
work_dir=$(mktemp -d)
export GNUPGHOME="$work_dir/gnupg"
mkdir -m 700 "$GNUPGHOME"
cleanup() {
    gpgconf --homedir "$GNUPGHOME" --kill gpg-agent 2>/dev/null || true
    rm -rf -- "$work_dir"
}
trap cleanup EXIT
# Jednorázový klíč patří pouze tomuto sestavení. Soukromá část se neexportuje.
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key \
    'Fujidora local RPM build' rsa3072 sign 0
fingerprint=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "fpr" && !seen++ { print $10 }')
[[ -n "$fingerprint" ]]
mkdir -p -- "$(dirname -- "$output")" "$(dirname -- "$public_key")"
cp -- "$input" "$output"
gpg --batch --armor --export "$fingerprint" > "$public_key"
[[ -s "$public_key" ]]
rpmsign --define '_openpgp_sign gpg' --define "_openpgp_sign_id $fingerprint" \
    --define "_gpg_name $fingerprint" --define "_gpg_path $GNUPGHOME" --addsign "$output"
# Ověření v oddělené databázi, bez importu do hostitelského RPM keyringu.
rpm_options=(--dbpath "$work_dir/rpmdb" --define "_keyringpath $work_dir/keyring")
rpm "${rpm_options[@]}" --initdb
rpmkeys "${rpm_options[@]}" --import "$public_key"
rpmkeys "${rpm_options[@]}" --checksig --verbose "$output"
