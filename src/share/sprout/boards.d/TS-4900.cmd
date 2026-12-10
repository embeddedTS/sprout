if test ! -e ${devtype} ${devnum}:${distro_bootpart} "/boot/dtbs-${release}/${fdtfile}"; then
    setenv fdtfile imx6${cpu}-ts4900.dtb
fi

if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/ts4900-fpga.bin && ice40 ${kernel_addr_r} ${filesize}; then
    echo "TS-4900 FPGA reloaded"
else
    echo "TS-4900 FPGA initialization failed"
    exit 1
fi
