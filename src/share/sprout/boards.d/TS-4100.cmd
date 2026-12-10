# LED outputs and BUS_DIR select the carrier mux. FPGA DIO_05 reads its output.
if test -z "${baseboardid}"; then
    i2c dev 2 || exit 1
    i2c read 28 1c.2 1 ${kernel_addr_r} || exit 1
    setexpr.b bb_red "*${kernel_addr_r}"
    i2c read 28 1b.2 1 ${kernel_addr_r} || exit 1
    setexpr.b bb_green "*${kernel_addr_r}"
    i2c read 28 39.2 1 ${kernel_addr_r} || exit 1
    setexpr.b bb_dir "*${kernel_addr_r}"
    i2c read 28 2a.2 1 ${kernel_addr_r} || exit 1
    setexpr.b bb_data "*${kernel_addr_r}"
    setexpr bb_input ${bb_data} \& fe
    setenv bb_read '
        i2c mw 28 2a.2 ${bb_input} || exit 1
        setenv bb_id 0
        setenv bb_bitmask 1
        for bb_bit in 0 1 2 3 4 5; do
            setexpr bb_r ${bb_bit} \& 1
            setexpr bb_r ${bb_r} \* 2
            setexpr bb_g ${bb_bit} \& 2
            setexpr bb_d ${bb_bit} \& 4
            setexpr bb_d ${bb_d} / 2
            for bb_reg in 1c 1b 39; do
                i2c read 28 ${bb_reg}.2 1 ${kernel_addr_r} || exit 1
                setexpr.b bb_old "*${kernel_addr_r}"
                setexpr bb_value ${bb_old} \& fd
                if test "${bb_reg}" = 1c; then setexpr bb_value ${bb_value} \| ${bb_r}; fi
                if test "${bb_reg}" = 1b; then setexpr bb_value ${bb_value} \| ${bb_g}; fi
                if test "${bb_reg}" = 39; then setexpr bb_value ${bb_value} \| ${bb_d}; fi
                i2c mw 28 ${bb_reg}.2 ${bb_value} || exit 1
                setexpr bb_value ${bb_value} \| 1
                i2c mw 28 ${bb_reg}.2 ${bb_value} || exit 1
            done
            i2c read 28 2a.2 1 ${kernel_addr_r} || exit 1
            setexpr.b bb_value "*${kernel_addr_r}"
            setexpr bb_value ${bb_value} \& 4
            if test "${bb_value}" = 4; then
                setexpr bb_id ${bb_id} \| ${bb_bitmask}
            fi
            setexpr bb_bitmask ${bb_bitmask} \* 2
        done'
    if run bb_read; then setenv baseboardid ${bb_id}; fi
    i2c mw 28 1c.2 ${bb_red}
    i2c mw 28 1b.2 ${bb_green}
    i2c mw 28 39.2 ${bb_dir}
    i2c mw 28 2a.2 ${bb_data}
    if test -z "${baseboardid}"; then
        echo "Sprout: TS-4100 carrier ID unavailable"
        exit 1
    fi
fi
if test -e ${devtype} ${devnum}:${distro_bootpart} "/boot/dtbs-${release}/imx6ul-ts4100-${baseboardid}.dtb"; then
    setenv fdtfile imx6ul-ts4100-${baseboardid}.dtb
fi
echo "Sprout: TS-4100 carrier ${baseboardid}"
