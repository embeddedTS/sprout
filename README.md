# Sprout

Sprout owns the image-wide boot policy and installs kernel boot artifacts. Its
configuration is `/etc/sprout/boot.conf`; the default `mode = "efi-uki"` builds
a Unified Kernel Image for EFI. Set `mode = "distroboot"` for images that use a
Sprout U-Boot platform installer. The selected mode applies to the whole image,
while platform-specific data (such as DTBs) remains input to that policy. Use
`mode = "custom-bootscr"` to compile `/etc/sprout/boot.source` into the
traditional `/boot/boot.ub` script artifact.

## EFI UKI configuration

EFI UKI mode requires systemd's UKI tools and EFI stubs, `device-tree-compiler`,
Python 3 and `python3-tomli`, and an EFI System Partition mounted at
`/boot/efi` by default. Firmware must support EFI and provide a root
`compatible`. U-Boot can
provide these interfaces when built with EFI support.

`/etc/sprout/boot.conf` is a TOML file:

```toml
mode = "efi-uki"
efi_mount = "/boot/efi"
cmdline = "/etc/kernel/cmdline"
dtbs = "/etc/sprout/dtbs.list"
overlays = "/etc/sprout/overlays.list"
# compatible = "vendor,board-a" # optional during offline image assembly
# private_key = "/etc/sprout/keys/db.key"
# certificate = "/etc/sprout/keys/db.crt"
# allow_unsigned = true # development only; Secure Boot requires a key
```

Set `/etc/kernel/cmdline` to the complete kernel command line. List all base
board DTBs in `/etc/sprout/dtbs.list`, one absolute path per line. If that list
is empty, Sprout discovers all DTBs under `/usr/lib/linux-image-VERSION`.
`ukify --devicetree-auto` puts each board DTB in the base UKI, where
`systemd-stub` selects the one matching firmware's first root compatible.
During offline image builds, set `compatible` when overlays need to be merged;
otherwise the firmware compatible is read from sysfs on a running target.

Keep overlays as independent inputs and list their paths in
`/etc/sprout/overlays.list` in application order:

```text
/etc/sprout/overlays/carrier.dtbo
/etc/sprout/overlays/display.dtbo
```

Blank lines and full-line comments are ignored. Paths are literal, and
`{version}` expands to the kernel version. Sprout leaves the input DTBs and
DTBOs unchanged, applies overlays in the listed order with `fdtoverlay`, and
places the resulting board DTB in a small UKI addon. This is the current
compatibility backend; it can be replaced with native DTBO addon sections
without changing the config or kernel-install hooks.

## Signing and installation

To sign the UKI and addon separately, set both `private_key` and `certificate`
to a local/customer Secure Boot key pair. Sprout verifies signatures before
publishing either generation and fails if configured signing fails. It never
records private key material. Without a key, unsigned output is allowed for
development only when Secure Boot is not enabled. Provision the certificate in
firmware db separately; signing does not enroll or enable Secure Boot.

The Debian kernel hooks call `kernel-install`, which builds a base UKI from the
kernel, initrd, command line, OS release, and board DTBs. It then builds an
addon from the selected base DTB and configured overlays. Inputs are hashed on
each run, so changes to the kernel, base DTBs, overlay list, overlay contents,
command line, or stubs regenerate the corresponding artifact. Overlay-only
changes reuse the unchanged signed base UKI. A selector is changed only after
both artifacts have been built and verified successfully.

```sh
sprout uki-install VERSION
sprout uki-refresh
```

`sprout uki-refresh` regenerates installed kernels after changes to files that
are not automatically noticed by package hooks. The optional path unit watches
the config, lists, and immediate files in the configured DTB/DTBO directories.

## Distroboot mode

Set `mode = "distroboot"` to use Sprout's generic U-Boot distroboot installer.
It stages the architecture-appropriate kernel filename, initramfs, and packaged
DTBs, then creates `/boot/boot.scr` with `mkimage`. ARM targets use `zImage` and `bootz`;
ARM64 targets use `Image` and `booti`. Both paths load `initrd.img` at
`ramdisk_addr_r` and pass it with its size to the kernel. The script sets `root=PARTUUID=...` from
U-Boot's selected distro boot partition and applies configured boot arguments.
The optional `distroboot_cmdline` setting replaces its default boot arguments.

## Boot and security boundaries

The base UKI is written under `EFI/Linux/`; an adjacent `.extra.d` directory
holds the addon. A boot manager or firmware entry must select that UKI, and the
adjacent addon directory must travel with it. The addon currently contains a
complete merged DTB, not raw DTBO sections. Stock systemd-stub may ignore a
missing or rejected addon, so this provides transactional artifact generation,
not a fail-closed requirement that every addon be loaded. It also does not
provide rollback protection, bind an addon to one exact UKI beyond the kernel
version, measure the final firmware-fixed-up tree into a TPM, or attest it.

## Validation

`python3 tests/test_uki.py -v` exercises UKI creation, ordered overlay merges,
signing, cache invalidation, and failure handling using the real system tools.
The distro-seed QEMU EFI test demonstrates installing the kernel package,
building the UKI and signed overlay addon, and booting them through U-Boot EFI.


`custom-bootscr` is for image-wide custom U-Boot commands such as the former
`cmdline_append` script. Sprout compiles the source with `mkimage` when a kernel
is installed and stages `/boot/boot.ub`, `/boot/boot.source`, the architecture's
kernel filename, `/boot/initrd.img`, and packaged DTBs. A custom boot flow can
load and pass that initramfs using U-Boot's `ramdisk_addr_r`. Sprout preserves
the configured script source as the source of truth.
