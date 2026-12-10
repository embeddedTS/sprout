if load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} /boot/ts4900-fpga.bin && ice40 ${kernel_addr_r} ${filesize}; then
    echo "Sprout: TS-4900 FPGA loaded"
else
    echo "Sprout: TS-4900 FPGA initialization failed"
    exit 1
fi
