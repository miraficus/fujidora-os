#!/bin/bash
set -euo pipefail
repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
for tool in rpmbuild rpmsign rpmkeys rpm gpg gpgconf; do
    command -v "$tool" >/dev/null || { echo "SKIP: chybí $tool"; exit 77; }
done
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT
mkdir -p "$work_dir/top"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
cat > "$work_dir/test.spec" <<'EOF'
Name: fujidora-signature-test
Version: 1
Release: 1
Summary: Local signing integration fixture
License: CC0-1.0
BuildArch: noarch
%description
Local signing integration fixture.
%install
mkdir -p %{buildroot}/usr/share/fujidora-signature-test
printf 'signing fixture\n' > %{buildroot}/usr/share/fujidora-signature-test/test.txt
%files
/usr/share/fujidora-signature-test/test.txt
EOF
rpmbuild --define "_topdir $work_dir/top" --define '_build_id_links none' -bb "$work_dir/test.spec"
input="$work_dir/top/RPMS/noarch/fujidora-signature-test-1-1.noarch.rpm"
original_sum=$(sha256sum "$input")
bash "$repo_dir/scripts/sign-local-rpm.sh" "$input" "$work_dir/signed.rpm" "$work_dir/public.asc"
[[ "$original_sum" == "$(sha256sum "$input")" ]]
rpm_options=(--dbpath "$work_dir/verifydb" --define "_keyringpath $work_dir/keyring")
rpm "${rpm_options[@]}" --initdb
if rpmkeys "${rpm_options[@]}" --checksig "$work_dir/signed.rpm"; then
    echo 'Ověření bez veřejného klíče nesmí projít.' >&2; exit 1
fi
rpmkeys "${rpm_options[@]}" --import "$work_dir/public.asc"
rpmkeys "${rpm_options[@]}" --checksig "$work_dir/signed.rpm"
python3 - "$work_dir/signed.rpm" "$work_dir/tampered.rpm" <<'PY'
from pathlib import Path
import sys
payload = bytearray(Path(sys.argv[1]).read_bytes())
payload[-1] ^= 1
Path(sys.argv[2]).write_bytes(payload)
PY
if rpmkeys "${rpm_options[@]}" --checksig "$work_dir/tampered.rpm"; then
    echo 'Ověření změněného balíčku nesmí projít.' >&2; exit 1
fi
echo 'PASS: signed copy verifies; missing key and tampered package rejected; original unchanged'
