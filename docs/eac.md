# EAC Linux v2 status in Fujidora

Last reviewed: 2026-12-27.

Epic launched Fortnite for Linux in beta on December 2, 2026. This is different from the older, per-game opt-in Wine/Proton support for EAC.

References:

- [Epic: Fortnite Linux beta](https://onlineservices.epicgames.com/news/eac-linux-v2-brings-fortnite-to-linux-in-beta)
- [Epic: system requirements and signing keys](https://onlineservices.epicgames.com/news/introducing-easy-anti-cheat-linux-v2)
- [CachyOS: dedicated EAC setup](https://wiki.cachyos.org/configuration/easy_anti_cheat/)
- [CachyOS Fedora COPR kernel variants](https://github.com/CachyOS/copr-linux-cachyos)

CachyOS/Arch ships a dedicated `linux-cachyos-eac` kernel and associated signed boot components. The Fedora COPR currently documents ordinary, LTS, RT and server kernels, not a Fedora RPM equivalent of that EAC kernel. Installing an Arch package into a Fedora image would not supply a supported Fedora kernel/module/update/boot integration.

Fujidora therefore retains ordinary CachyOS for general use and includes the official signed Fedora kernel as an alternative. This is preparation, not verified support or an automatic EAC setup. The Fedora signing key is on Epic's published recognized-key list. The unsigned ordinary COPR CachyOS kernel cannot substitute for that signed boot path.

Before advertising Fortnite/EAC v2 support, test all of the following on an installed UEFI system:

- Secure Boot with a bootloader, kernel and kernel modules accepted under Epic's recognized-key policy.
- TPM 2.0 and complete measured-boot records.
- Enabled IOMMU with passthrough disabled where Epic requires it.
- Kernel lockdown in integrity mode, kexec disabled and BPF LSM active alongside the usual Fedora security policy.
- Compatible signed GPU/out-of-tree drivers. Adding a local MOK or disabling shim validation can violate the EAC requirements even when an ordinary boot works.
- The current game's supported launcher/Proton path and its official EAC service setup.

The build scripts do not install an EAC service, change firmware keys, enable lockdown on all boots, or disable Secure Boot checks. Do not follow CachyOS's pacman/mkinitcpio setup verbatim on Fedora. A separate boot entry alone is insufficient without satisfying the full trust chain and hardware requirements. Fortnite and other games still require individual compatibility tests; supporting one does not enable every EAC game.
