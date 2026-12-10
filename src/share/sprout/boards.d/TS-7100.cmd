if test -n "${io_model}"; then
    setexpr sprout_io_model fmt %d ${io_model}
    setenv fdtfile imx6ul-ts7100-${sprout_io_model}.dtb
fi

if test -e ${devtype} ${devnum}:${distro_bootpart} /boot/ts7100-fpga.vme; then
    if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/ts7100-fpga.vme && fpga load 0 ${kernel_addr_r} ${filesize}; then
        echo "Sprout: TS-7100 FPGA loaded"
    else
        echo "Sprout: TS-7100 FPGA SRAM load failed"
        exit 1
    fi
fi
