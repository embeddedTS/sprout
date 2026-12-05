# Sprout

Sprout generates `/boot/extlinux/extlinux.conf` from installed embeddedTS
kernel packages that contain a signed U-Boot FIT. It copies each matching
FIT into `/boot/sprout` and updates the menu after the corresponding kernel
package is installed or removed.

Enable it by creating `/etc/sprout/extlinux.conf` and running
`sprout update --require-entries`. For a TS-7250-V3 Rev C booting with an
ext4 root filesystem on eMMC partition 1, use:

```ini
[boot]
fit_config = conf-imx6ul-ts7250v3
options = console=ttymxc0,115200 root=/dev/mmcblk0p1 rootwait rw
```

Rev A uses `conf-imx6ul-ts7250v3-reva`. Sprout lists all installed FIT
kernels with the configured board and boots the newest by default. To keep
an older installed release as the default, set `default_kernel` to its full
kernel release in the same file and run `sprout update`.

The FIT signatures are produced by kernel packaging. U-Boot must have the
public key in its control device tree to enforce those signatures.
