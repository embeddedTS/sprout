# Sprout

Sprout keeps boot files in sync with installed Linux kernels on embeddedTS
boards. The Debian package installs hooks that run when a kernel or initramfs
changes.

## EFI boot

On an image built with Sprout DT boot, U-Boot starts the Sprout EFI launcher.
The launcher selects a device tree for the board from
`EFI/sprout/dtbs.itb`, applies requested overlays and firmware fixups, and
starts the EFI executable chosen when the launcher was built. GRUB selects
the Linux kernel.

The image should mount the EFI System Partition at `/boot/efi` and provide
`/etc/sprout/efi.conf`. For tsimx6ul, use:

```ini
[efi]
arch = arm
match = imx6ul-ts.*
layout = single
```

Use `arch = arm64` for ARM64 and set `match` to the platform's DTB filename
pattern. Run `sudo sprout efi-dtbs` to refresh the bundle for the newest
installed kernel. Use `--select RELEASE` to build it for an older installed
kernel. For a rollback, select the matching kernel in GRUB as well.

## Boot without an initramfs

Sprout adds a GRUB entry for the newest kernel when the root filesystem is
plain ext4 on eMMC and the kernel has the required storage and filesystem
support built in. The normal GRUB default still applies. After testing the
entry on the target, you can set `GRUB_DEFAULT=sprout-no-initramfs` and run
`sudo update-grub` to select it automatically.

## Building an EFI image

The Sprout package installs the hooks and tools. The image build supplies the
EFI launcher and its next executable. For example:

```sh
efi/build-launcher.sh SHIM_BUILD LIBFDT_SOURCE BOOTARM.EFI /EFI/debian/grubarm.efi TRUSTED_KEYS
CROSS_COMPILE=aarch64-linux-gnu- efi/build-launcher.sh SHIM_BUILD LIBFDT_SOURCE BOOTAA64.EFI /EFI/debian/shimaa64.efi TRUSTED_KEYS
```

Use build libraries for the target architecture. The optional key directory
contains RSA-3072 public keys (`.pem`) or certificates (`.crt`). Install
the launcher in the ESP's EFI boot path. Stage the selected kernel's DTB
bundle with `sprout efi-dtbs --root ROOT --esp ESP`. Sprout copies the
kernel package's signed bundle to `EFI/sprout/dtbs.itb` when available.

Sprout uses native FIT configuration signatures. When Secure Boot is on or
its state is unknown, Sprout verifies the configuration against its embedded
keys and checks the bytes of each device tree it uses. A locally generated
unsigned bundle can boot when firmware explicitly reports Secure Boot is
off.

## Direct Linux EFI boot

Release packages built with EFI signing supply signed ARM32 and ARM64
launchers in `/usr/lib/sprout`. Their next executable is
`/EFI/sprout/linux.efi` on the ESP. Place the signed EFI kernel from its
Debian package at that path. The launcher forwards U-Boot's EFI load
options to Linux. Set the root options in U-Boot and use
`initrd=\EFI\sprout\initrd.img` if the image uses a separate initramfs.

## License

Sprout is licensed under [BSD-2-Clause](LICENSE).
