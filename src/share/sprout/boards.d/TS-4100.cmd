if test -n "${baseboardid}" && test -e ${devtype} ${devnum}:${distro_bootpart} "/boot/dtbs-${release}/imx6ul-ts4100-${baseboardid}.dtb"; then
    setenv fdtfile imx6ul-ts4100-${baseboardid}.dtb
fi
