if test -e ${devtype} ${devnum}:${distro_bootpart} /boot/ts7100-fpga.vme; then
    if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/ts7100-fpga.vme && fpga load 0 ${kernel_addr_r} ${filesize}; then
        echo "TS-7100 FPGA reloaded"
    else
        echo "TS-7100 FPGA SRAM load failed"
        exit 1
    fi
fi
