# U-Boot's script boot method supplies the device and partition it scanned.
if test -z "${devtype}" || test -z "${devnum}" || test -z "${distro_bootpart}"; then
    echo "Sprout: missing boot device or partition"
    exit 1
fi
setenv fit_addr ${kernel_addr_r}
if load ${devtype} ${devnum}:${distro_bootpart} ${fit_addr} /boot/sprout/active.itb; then
    source ${fit_addr}#boot
fi
