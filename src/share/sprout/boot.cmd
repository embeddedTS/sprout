part uuid ${devtype} ${devnum}:${distro_bootpart} sprout_root || exit 1
setenv bootargs root=PARTUUID=${sprout_root} rootwait rw loglevel=4
if test -n "${console}"; then
    setenv bootargs "${bootargs} console=${console}"
fi

setenv sprout_first ${sprout_default}
if test -n "${sprout_release}"; then
    setenv sprout_first
    for sprout_candidate in ${sprout_releases}; do
        if test "${sprout_release}" = "${sprout_candidate}"; then
            setenv sprout_first "${sprout_candidate}"
        fi
    done
    if test -z "${sprout_first}"; then
        echo "Sprout: requested release ${sprout_release} is not installed"
        echo "Sprout: installed releases: ${sprout_releases}"
        exit 1
    fi
fi
setenv sprout_candidates "${sprout_first}"
for sprout_candidate in ${sprout_releases}; do
    if test "${sprout_candidate}" != "${sprout_first}"; then
        setenv sprout_candidates "${sprout_candidates} ${sprout_candidate}"
    fi
done

for sprout_candidate in ${sprout_candidates}; do
    echo "Sprout: trying ${sprout_candidate} (${fdtfile})"
    setenv sprout_dtbs /boot/dtbs-${sprout_candidate}
    setenv sprout_fdt ${fdtfile}
    if test -n "${sprout_dtb_fallback}" && test -e ${devtype} ${devnum}:${distro_bootpart} ${sprout_dtbs}/${sprout_fdt}; then
        echo "Sprout: found ${sprout_fdt}"
    elif test -n "${sprout_dtb_fallback}"; then
        setenv sprout_fdt ${sprout_dtb_fallback}
    fi
    if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/${sprout_kernel_name}-${sprout_candidate} && load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} ${sprout_dtbs}/${sprout_fdt} && fdt addr ${fdt_addr_r} && fdt resize 0x10000; then
        setenv sprout_ok yes
        if test -z "${fdtoverlay_addr_r}"; then
            setexpr fdtoverlay_addr_r ${fdt_addr_r} + 0x100000
        fi
        if extension scan && extension list; then
            setenv extension_overlay_addr ${fdtoverlay_addr_r}
            setenv extension_overlay_cmd 'load ${devtype} ${devnum}:${distro_bootpart} ${extension_overlay_addr} ${sprout_dtbs}/${extension_overlay_name}'
            if extension apply all; then
                setenv sprout_ok yes
            else
                setenv sprout_ok no
            fi
        fi
        for sprout_overlay in ${sprout_local_overlays}; do
            if test "${sprout_ok}" = yes; then
                if load ${devtype} ${devnum}:${distro_bootpart} ${fdtoverlay_addr_r} /boot/overlays.d/${sprout_overlay} && fdt apply ${fdtoverlay_addr_r}; then
                    echo "Sprout: applied ${sprout_overlay}"
                else
                    echo "Sprout: failed to apply ${sprout_overlay}"
                    setenv sprout_ok no
                fi
            fi
        done

        setenv sprout_initrd -
        if test "${sprout_ok}" = yes && test "${sprout_initramfs}" = yes; then
            if test -z "${ramdisk_addr_r}"; then
                setexpr ramdisk_addr_r ${fdt_addr_r} + 0x800000
            fi
            if load ${devtype} ${devnum}:${distro_bootpart} ${ramdisk_addr_r} /boot/initrd.img-${sprout_candidate}; then
                setenv sprout_initrd "${ramdisk_addr_r}:${filesize}"
            else
                setenv sprout_ok no
            fi
        fi
        if test "${sprout_ok}" = yes; then
            ${sprout_boot_command} ${kernel_addr_r} "${sprout_initrd}" ${fdt_addr_r}
        fi
    fi
    echo "Sprout: ${sprout_candidate} did not boot"
done
exit 1
