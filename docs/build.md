# Building and testing Fujidora

[Back to README](../README.md) · [Development notes](development.md) · [Changelog](../CHANGELOG.md)

Run the following commands from the repository root. The normal development and build entry point is `main`.

## Build on your PC

On Fedora, install Podman once and clone the repository (the default branch is `main`):

```bash
sudo dnf install git podman
git clone https://github.com/miraficus/fujidora-os.git
cd fujidora-os
./build.sh
```

The script starts a **rootful privileged Fedora 45 container**, because KIWI needs mounts and loop devices. It asks for sudo when necessary. Build tools are installed inside that container. The temporary build root under `/var/tmp` uses an anonymous disk-backed Podman volume, so KIWI can preserve SELinux extended attributes instead of writing them to the container overlay filesystem. `--rm` removes this temporary volume on exit; output and cache remain in their host directories. Your checkout is mounted read-only. Use a trusted checkout; this is a system image build, not a sandbox for untrusted code.

The result is in `out/`: an ISO, its `.iso.sha256`, timestamped logs and an input manifest. Intermediate image trees live inside the temporary container and disappear when it exits. You need substantial free disk space in Podman's rootful storage as well as room for the ISO; start with at least 40 GiB free and allow more as the image grows.

Options:

```bash
./build.sh --output-dir "$HOME/Stažené/Fujidora" --cache-dir "$HOME/.cache/fujidora-build"
./build.sh --regreet-rpm "$HOME/Stažené/regreet-miraficus-0.5.0-1.fc45.x86_64.rpm"
```

The optional RPM must be the GTK `regreet-miraficus` package for Fedora 45 x86_64. Download and unpack it from the ReGreet repository's Fedora RPM workflow first. This avoids compiling the greeter. Without it, the script builds the GTK commit pinned in `build.env`, verifies the checkout and caches the resulting RPM. Changing the pin rebuilds the package. The Qt branch is not used.

`.build-cache/` stores the greeter RPM and DNF/KIWI downloads between builds. The cache and files are created by root inside the container; removing the whole cache may require sudo. Parallel builds sharing a cache are rejected. `out/` and `.build-cache/` are excluded from git. A new build can replace an ISO of the same version in the output directory, so copy aside images you want to keep.

Local and GitHub builds both call `scripts/build-image.sh`. The script stages the KIWI description, creates a temporary RPM repository for ReGreet, checks local assets and XML, builds the image, pads it and calculates its final SHA256. The temporary RPM repository is not configured in the installed system. ReGreet updates are made by rebuilding the image or installing a newer RPM; there is no remote ReGreet update repository yet.

Direct `kiwi-ng system build --description .` is insufficient because it does not prepare the local ReGreet RPM repository. Use the wrapper. The lower-level `scripts/build-image.sh OUTPUT CACHE [RPM]` is intended for the Fedora 45 container and Actions.

## GitHub Actions fallback

Both workflows remain available through **Run workflow**; use `main` for the current base, or select a specific branch for testing. Download the `Fujidora-Live-ISO` artifact and extract the ISO before writing it to a USB drive. The `.iso.sha256` applies to the extracted ISO.

`Build Fujidora F45 Artifact` is manual. `Build Fujidora F45 ISO` is manual or triggered by `v*` tags; it uploads an artifact and additionally publishes an ISO/checksum release only for a tag. A manual run on a branch does not create a release. Tags trigger one build, not two. Logs are retained even if a build fails.

## ISO finalization and VM testing

The common build script runs `scripts/pad-iso.py` to ensure 300 KiB of readable space beyond the ISO9660 volume and calculate the final checksum. This fixes the earlier GRUB end-of-disc read corruption/triple fault. The operation is idempotent and rejects a truncated image. Do not remove it when changing the build process.

Create a disposable installation disk **once**:

```bash
qemu-img create -f qcow2 fujidora-test.qcow2 64G
qemu-system-x86_64 -enable-kvm -cpu host -m 8192 -smp 4 -boot d \
  -cdrom out/fujidora.x86_64-1.0.0.iso \
  -drive file=fujidora-test.qcow2,format=qcow2,if=virtio \
  -no-reboot -no-shutdown
```

Verify live startup, automatic Anaconda WebUI startup, account creation and disk installation. Remove the CD-ROM when testing the installed system. Confirm that your new account works, `liveuser` is absent and both kernels have boot entries. Test UEFI separately with OVMF. A BIOS/QEMU boot test alone cannot establish Secure Boot or EAC compatibility.

## Updating an existing main checkout

```bash
git pull --ff-only
./build.sh
```

Keep the existing `.build-cache/` when retrying after a configuration fix. The greeter RPM and package downloads can be reused. See [RPM signature verification](development.md#rpm-signature-verification) for the bootstrap trust-key fix.
