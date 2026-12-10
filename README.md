# Sprout

Sprout generates a FIT-format `/boot/boot.scr` for U-Boot Standard Boot on
Arm. The kernel, device trees, and initramfs are separate files.

Install Sprout and an Arm kernel package that provides
`/boot/vmlinuz-<release>` and DTBs in `/usr/lib/linux-image-<release>/`.
Sprout stages the kernel as `/boot/zImage-<release>` on 32-bit Arm or
`/boot/Image-<release>` on Arm64 and copies its device trees into
`/boot/dtbs-<release>/`. U-Boot uses `fdtfile` to pick the base device tree.

Where supported, U-Boot applies detected extension overlays from the selected
release's DTB directory. It then applies `/boot/overlays.d/*.dtbo` in filename
order. Use numeric prefixes to control the order.

Sprout defaults to the newest installed release. To pick another installed
release for one boot, run at the U-Boot prompt:

```text
setenv sprout_release 6.18.67.1-ts-tsimx6ul
bootflow scan -b
```

Use `saveenv` to keep the selection across reboots. If the candidate fails
before Linux takes control, the script tries the other installed releases.
A failure after handoff requires manual recovery.

Set `INITRAMFS=no` in `/etc/sprout.conf` to skip the initramfs. Run
`update-sprout` after editing this setting or changing local overlays.
Kernel and initramfs package hooks also refresh the boot files.

The firmware needs the Standard Boot script method, the FDT commands, and
`bootz` on 32-bit Arm or `booti` on Arm64. The root filesystem and boot files
must be on the partition found by Standard Boot.

## Board scripts

A board can optionally provide a U-Boot script named after `BOARD_NAME`, such
as `TS-4900.cmd`. Sprout packs every `.cmd` from
`/usr/share/sprout/boards.d/` and `/etc/sprout/boards.d/` into `boot.scr`.
A local file replaces the package file for the same board. Run
`update-sprout` after adding, changing, or removing a script.

The matching script runs before Sprout tries any kernel. It can set variables
such as `fdtfile` and return to the shared boot path, or launch Linux itself.
Use `exit 1` to stop the boot after a required board operation fails. On boards
with a hook Sprout reloads the FIT at `fdt_addr_r`. Keep that region intact if
the hook needs to call another script from the FIT.

The TS-4100 hook uses the firmware's `baseboardid` or reads the carrier mux
through the FPGA. It prefers the carrier DTB when the selected kernel ships it.
