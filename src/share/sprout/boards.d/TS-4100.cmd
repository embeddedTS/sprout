setenv fdtfile imx6ul-ts4100.dtb
if test -n "${baseboard_id}" && test -e ${devtype} ${devnum}:${distro_bootpart} "/boot/dtbs-${release}/imx6ul-ts4100-${baseboard_id}.dtb"; then
    setenv fdtfile imx6ul-ts4100-${baseboard_id}.dtb
fi

if test -e ${devtype} ${devnum}:${distro_bootpart} /boot/ts4100-fpga.vme; then
    if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/ts4100-fpga.vme && fpga load 0 ${kernel_addr_r} ${filesize}; then
        echo "TS-4100 FPGA reloaded"
    else
        echo "TS-4100 FPGA SRAM load failed"
        exit 1
    fi
fi
