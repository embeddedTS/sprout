# Sprout

Sprout generates a FIT-format `/boot/boot.scr` for U-Boot Standard Boot on Arm. Install
Sprout and a kernel package that supplies
`/usr/lib/linux-image-<release>/kernel.itb` on the bootable root partition.

The script selects the base device tree using U-Boot's `fdtfile`. Where
supported, it applies overlays for detected extension boards from the kernel
FIT. It then applies the `.dtbo` files in `/boot/overlays.d/` in filename order.
Use numeric prefixes to control that order.

Set `INITRAMFS=no` in `/etc/sprout.conf` to skip the initramfs. Run
`update-sprout` after editing this setting or changing local overlays.
Kernel and initramfs package hooks also regenerate the script.

If an installed kernel fails before Linux takes control, the script tries the
next installed kernel FIT. A failure after handoff requires a manual recovery.

The firmware needs the script boot method, native FIT boot, `imxtract`,
`setexpr` with regex support, and the FDT commands. The generated script uses
the root partition found by Standard Boot.
