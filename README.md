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
