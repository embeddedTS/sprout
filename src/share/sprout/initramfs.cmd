if test -z "${ramdisk_addr_r}"; then
    setexpr ramdisk_addr_r ${fdt_addr_r} + 0x800000
fi
load ${devtype} ${devnum}:${distro_bootpart} ${ramdisk_addr_r} "/boot/initrd.img-${release}" || exit 1
setenv initrd ${ramdisk_addr_r}:${filesize}
