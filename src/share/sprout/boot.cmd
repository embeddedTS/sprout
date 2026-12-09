if test -z "${devtype}" || test -z "${devnum}" || test -z "${distro_bootpart}"; then
    echo "Sprout: no Boot Standard partition"
    exit 1
fi
if test -z "${kernel_addr_r}" || test -z "${fdt_addr_r}" || test -z "${fdtfile}"; then
    echo "Sprout: kernel_addr_r, fdt_addr_r and fdtfile are required"
    exit 1
fi

setenv sprout_disk "${devnum}:${distro_bootpart}"
if part uuid ${devtype} ${sprout_disk} sprout_root; then
    setenv bootargs root=PARTUUID=${sprout_root} rootwait rw loglevel=4
else
    echo "Sprout: cannot determine root PARTUUID"
    exit 1
fi

setenv sprout_board ${fdtfile}
setexpr sprout_board sub '^.*/' '' "${sprout_board}"
setexpr sprout_board sub '[.]dtb$' '' "${sprout_board}"
if test -n "${console}"; then
    setenv bootargs "${bootargs} console=${console}"
fi

setenv sprout_overlay_addr ${fdtoverlay_addr_r}
if test -z "${sprout_overlay_addr}"; then
    setexpr sprout_overlay_addr ${fdt_addr_r} + 0x100000
fi
setenv sprout_ramdisk_addr ${ramdisk_addr_r}
if test -z "${sprout_ramdisk_addr}"; then
    setexpr sprout_ramdisk_addr ${fdt_addr_r} + 0x800000
fi

# Only touch FPGA SRAM. All paths are on the selected boot device.
if setexpr sprout_model sub "^.*ts4900.*$" ts4900 "${sprout_board}" && test "${sprout_model}" = ts4900; then
    if load ${devtype} ${sprout_disk} ${kernel_addr_r} /boot/ts4900-fpga.bin && ice40 ${kernel_addr_r} ${filesize}; then
        echo "Sprout: TS-4900 FPGA loaded"
    else
        echo "Sprout: TS-4900 FPGA initialization failed"
        exit 1
    fi
fi

for sprout_fpga_model in ts7970 ts7990; do
    if setexpr sprout_model sub "^.*${sprout_fpga_model}.*$" "${sprout_fpga_model}" "${sprout_board}" && test "${sprout_model}" = "${sprout_fpga_model}"; then
        if load ${devtype} ${sprout_disk} ${kernel_addr_r} /boot/${sprout_fpga_model}-fpga.vme; then
            if fpga load 0 ${kernel_addr_r} ${filesize}; then
                echo "Sprout: ${sprout_fpga_model} FPGA loaded"
            else
                echo "Sprout: FPGA SRAM load failed"
                exit 1
            fi
        fi
    fi
done

for sprout_release in ${sprout_releases}; do
    echo "Sprout: trying ${sprout_release} (${sprout_board})"
    if load ${devtype} ${sprout_disk} ${kernel_addr_r} /usr/lib/linux-image-${sprout_release}/kernel.itb && imxtract ${kernel_addr_r} fdt-${sprout_board} ${fdt_addr_r} && fdt addr ${fdt_addr_r} && fdt resize 0x10000; then
        setenv sprout_ok yes
        if extension scan && extension list; then
            setenv extension_overlay_addr ${sprout_overlay_addr}
            setenv extension_overlay_cmd 'imxtract ${kernel_addr_r} ${extension_overlay_name} ${extension_overlay_addr}'
            if extension apply all; then
                setenv sprout_ok yes
            else
                setenv sprout_ok no
            fi
        fi
        for sprout_overlay in ${sprout_local_overlays}; do
            if test "${sprout_ok}" = yes; then
                if load ${devtype} ${sprout_disk} ${sprout_overlay_addr} /boot/overlays.d/${sprout_overlay} && fdt apply ${sprout_overlay_addr}; then
                    echo "Sprout: applied ${sprout_overlay}"
                else
                    echo "Sprout: failed to apply ${sprout_overlay}"
                    setenv sprout_ok no
                fi
            fi
        done

        setenv sprout_initrd -
        if test "${sprout_ok}" = yes && test "${sprout_initramfs}" = yes; then
            if load ${devtype} ${sprout_disk} ${sprout_ramdisk_addr} /boot/initrd.img-${sprout_release}; then
                setenv sprout_initrd "${sprout_ramdisk_addr}:${filesize}"
            else
                setenv sprout_ok no
            fi
        fi
        if test "${sprout_ok}" = yes; then
            bootm "${kernel_addr_r}#conf-${sprout_board}" "${sprout_initrd}" ${fdt_addr_r}
        fi
    fi
    echo "Sprout: ${sprout_release} did not boot"
done
exit 1
