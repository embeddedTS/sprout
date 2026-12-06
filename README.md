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
leaves the ESP and its existing EFI executables alone. The embeddedTS EFI
launcher pins the DT bundle's digest, so rebuilding and authenticating that
launcher is part of deploying a replacement bundle.
