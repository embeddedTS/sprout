for overlay in @OVERLAYS@; do
    load ${devtype} ${devnum}:${distro_bootpart} ${fdtoverlay_addr_r} "/boot/overlays.d/${overlay}" && fdt apply ${fdtoverlay_addr_r} || exit 1
done
