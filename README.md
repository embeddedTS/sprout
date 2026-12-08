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
EFI launcher and its next executable. Generate the initial bundle from the
staged root filesystem with `sprout efi-dtbs --root ROOT --esp ESP`, then
pass that bundle to the launcher build. For example:

```sh
efi/build-launcher.sh SHIM_BUILD LIBFDT_SOURCE DTB_FIT BOOTARM.EFI /EFI/debian/grubarm.efi
CROSS_COMPILE=aarch64-linux-gnu- efi/build-launcher.sh SHIM_BUILD LIBFDT_SOURCE DTB_FIT BOOTAA64.EFI /EFI/debian/shimaa64.efi
```

Use build libraries for the target architecture. Install the launcher in the
ESP's EFI boot path and the bundle at `EFI/sprout/dtbs.itb`.

When firmware explicitly reports Secure Boot is off, Sprout skips bundle
authentication. Otherwise, Sprout accepts the bundle pinned at build time
or any bundle signed by an embedded DTB signing key. To embed keys,
pass a directory as the optional sixth build argument. Add one or more
2048- to 4096-bit RSA public keys as PEM files (`.pem`) or PEM certificates
(`.crt`). During a key rotation, build a launcher that trusts both keys
before changing the signing key.

Sign the complete FIT with RSA PKCS#1 v1.5 and SHA-256, then install the raw
signature next to it as `EFI/sprout/dtbs.itb.sig`.

```sh
openssl dgst -sha256 -sign DTB_SIGNING_KEY -out dtbs.itb.sig dtbs.itb
```

Set `update_bundle = false` when the deployed bundle is updated by a signed
release. This keeps local kernel hooks from replacing it with an unsigned
bundle. The signature covers the complete FIT, including overlays.
Firmware applies its verification policy separately to the next EFI
executable.

## Other U-Boot setups

Sprout also supports extlinux with `/etc/sprout/extlinux.conf` and embedded
FIT scripts with `/etc/sprout/fit.conf`. These modes require matching U-Boot
support. Sprout can generate unsigned FITs locally when the kernel package
supplies none. Set `allow_unsigned_fallback = false` in the `[boot]` section
to require package-supplied FITs.

## License

Sprout is licensed under [BSD-2-Clause](LICENSE).
