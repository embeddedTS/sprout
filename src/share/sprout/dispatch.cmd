# The Standard Boot buffer has no public address. Reload it only for a hook.
for hook in @BOARDS@; do
    if test "${hook}" = "${BOARD_NAME}"; then
        load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} /boot/boot.scr || exit 1
        source ${fdt_addr_r}:board-${hook} || exit 1
    fi
done
