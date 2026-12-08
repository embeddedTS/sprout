# Sprout

Sprout generates `/boot/extlinux/extlinux.conf` from installed Linux kernels
and updates the menu when a kernel is installed or removed or its initramfs
is regenerated. It copies package-supplied FITs into `/boot/sprout`.

Enable it by creating `/etc/sprout/extlinux.conf` and running
`sprout update --require-entries`. For a TS-7250-V3 Rev C booting with an
ext4 root filesystem on eMMC partition 1, use:

```ini
[boot]
options = console=ttymxc0,115200 root=/dev/mmcblk0p1 rootwait rw
```

U-Boot selects the board configuration from the FIT. For U-Boot builds
that select by `fdtfile`, the selected DTB filename maps to the
`conf-<filename stem>` configuration. Older firmware can use the optional
`fit_config` setting as an explicit override.

Set `use_fdtfile = true` when stock U-Boot should use `FDTDIR` to load the
DTB named by `fdtfile`. This mode expects the boot menu, the FIT, and the
kernel package's DTB directory on the same filesystem. The selected DTB
is loaded separately from the FIT, so the FIT signature does not cover
the DTB passed to Linux in this mode.

When a kernel has no packaged FIT, Sprout uses its `/boot/vmlinuz-VERSION`
and the matching DTBs under `/usr/lib/linux-image-VERSION` to build an
unsigned FIT. It includes `/boot/initrd.img-VERSION` when present. Supported
kernel formats are ARM zImage and ARM64 Image or Image.gz. This path
requires U-Boot support for selecting an embedded DTB and loading that
architecture's kernel from a FIT.

Locally generated entries are labeled unsigned. Sprout defaults to the
newest package-supplied FIT when one is available. Set `default_kernel` to
pin a release or set `allow_unsigned_fallback = false` in `[boot]` to disable
local generation. Firmware enforcing FIT signatures requires a signed image.

## Embedded FIT script

Create `/etc/sprout/fit.conf` with a `[boot]` section to select FIT script
mode. Set `allow_unsigned_fallback = false` if only packaged boot FITs
should be selected. `default_kernel` can pin an installed kernel release.

Sprout publishes `/boot/sprout/active.itb` and, when available,
`/boot/sprout/previous.itb`. A U-Boot boot entry loads one of these FITs,
sets `fit_addr` to its load address, and runs `source ${fit_addr}#boot`.
The embedded script uses U-Boot's `fdtfile` and optionally
`sprout_overlays`, an ordered list of FIT overlay configuration names.
On images with root and boot on the same partition, the script uses
`devtype`, `devnum`, and `distro_bootpart` to derive the root PARTUUID.
A caller can instead provide bootargs and omit the partition context.

The kernel packager and Sprout's unsigned builder use the same
`src/share/boot.cmd`. Use a board-provisioned verification policy for
signed boots.

The embedded-script mode uses EFI exclusively. Boot Standard discovers the
small `/boot/boot.scr` FIT, which loads `active.itb`. Release packages carry
both signed FITs, while the local fallback builds both unsigned. The embedded
kernel must have an EFI stub. U-Boot needs FIT script boot and EFI FIT support.

## Device-tree FIT for a manually installed EFI kernel

Use `sprout dtb-fit RELEASE OUTPUT.itb --arch arm --match 'imx6ul-ts.*'` to
stage a DT-only FIT from an installed kernel's device-tree files. This mode
leaves the ESP and its existing EFI executables alone.

## Versioned device trees on the EFI System Partition

On a system using an embeddedTS EFI launcher built with local DT bundles
enabled, create `/etc/sprout/efi.conf` with the platform's architecture and
device-tree filename pattern. For tsimx6ul, use:

```ini
[efi]
arch = arm
match = imx6ul-ts.*
```

With the ESP mounted at `/boot/efi`, run `sprout efi-dtbs`. Sprout builds
one FIT per installed kernel and updates `EFI/embeddedts/dtbs.conf` after
writing its targets. The first line names the newest kernel's FIT. The
second line, when present, names the next available bundle. Kernel package
hooks refresh the selection on install and removal.

Run `sprout efi-dtbs --select RELEASE` to use an older installed kernel's
device trees, or run `sprout efi-dtbs` to return to newest. If Linux cannot
boot, mount the ESP from rescue media and swap the two lines of
`EFI/embeddedts/dtbs.conf`. GRUB's kernel selection is independent of this
file. The launcher accepts local bundles only with Secure Boot off.

## Optional GRUB entry without an initramfs

On a qualified i.MX image with plain ext4 on eMMC, put the installed Linux
kernel flavour (the suffix after its release number) on a single line in
`/etc/sprout/grub-no-initramfs` and run `sudo update-grub`. For example, on
a TS-9370 using the embeddedTS NXP kernel:

```sh
printf '%s\n' ts-tsimx93-nxp | sudo tee /etc/sprout/grub-no-initramfs
sudo update-grub
```

The menu entry follows the newest installed kernel of that flavour. Qualify
the flavour for direct root mounting on the target hardware before enabling
the entry. The kernel needs built-in support for the partition table, eMMC
controller, and ext4. The generator checks the root device and storage and
filesystem kernel settings.

To boot the entry automatically, set `GRUB_DEFAULT=sprout-no-initramfs` in
a local file such as `/etc/default/grub.d/99-sprout-default.cfg` and rerun
`sudo update-grub`. The entry ID stays the same across kernel updates. The
ordinary Debian entries with initramfs remain available. Remove the policy
file and any default override, then rerun `sudo update-grub`, to opt out.

## Sprout DT boot

The ARM EFI launcher source and build script live in `efi/`. Build the
launcher with an explicit EFI System Partition path for the next executable.
Install the build-time FIT on the ESP as `EFI/sprout/dtbs.itb`. The launcher
selects the DTB by the firmware's primary compatible, applies the requested
overlays, and runs U-Boot's EFI DT fixups before loading the next executable.

For example, build an ARM32 launcher that starts Debian GRUB, or an ARM64
launcher that starts Debian shim. Use a build directory for the target
architecture.

```sh
efi/build-launcher.sh BUILT_SHIM_DIR LIBFDT_DIR DTB_FIT BOOTARM.EFI /EFI/debian/grubarm.efi
CROSS_COMPILE=aarch64-linux-gnu- efi/build-launcher.sh BUILT_SHIM_DIR LIBFDT_DIR DTB_FIT BOOTAA64.EFI /EFI/debian/shimaa64.efi
```

Sprout loads the selected executable through UEFI `LoadImage()`, where
firmware applies its Secure Boot policy.

Set `layout = single` in the `[efi]` section of `/etc/sprout/efi.conf` when
installing this launcher. Sprout then updates the one FIT in place. Existing
EFI installations with no layout setting continue to use their older launcher
and selector. Use `sprout efi-dtbs --select RELEASE` from a running or rescue
system to regenerate the single file for an older installed kernel.

The launcher pins the digest of the build-time FIT. Replacements are accepted
only with Secure Boot explicitly off. For a pinned deployment, set
`update_bundle = false` and deploy the launcher and its matching FIT together.
