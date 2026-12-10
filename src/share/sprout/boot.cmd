part uuid ${devtype} ${devnum}:${distro_bootpart} rootuuid || exit 1
setenv bootargs root=PARTUUID=${rootuuid} rootwait rw loglevel=4
if test -n "${console}"; then
    setenv bootargs "${bootargs} console=${console}"
fi

echo "Booting ${release} (${fdtfile})"
load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} "/boot/@KERNEL@-${release}" || exit 1
load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} "/boot/dtbs-${release}/${fdtfile}" || exit 1

if test -z "${fdtoverlay_addr_r}"; then
    setexpr fdtoverlay_addr_r ${fdt_addr_r} + 0x100000
fi
setexpr fdtsize ${fdtoverlay_addr_r} - ${fdt_addr_r}
fdt move ${fdt_addr_r} ${fdt_addr_r} ${fdtsize} || exit 1

if extension scan && extension list; then
    setenv extension_overlay_addr ${fdtoverlay_addr_r}
    setenv extension_overlay_cmd 'load ${devtype} ${devnum}:${distro_bootpart} ${extension_overlay_addr} "/boot/dtbs-${release}/${extension_overlay_name}"'
    extension apply all || exit 1
fi
@LOCAL_OVERLAYS@
@INITRAMFS@
@BOOT@ ${kernel_addr_r} ${initrd} ${fdt_addr_r}
