# The Standard Boot buffer has no public address. Reload it only for a hook.
for hook in @BOARDS@; do
    if test "${hook}" = "${BOARD_NAME}"; then
        echo "Sprout: board hook ${hook}"
        if load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} /boot/boot.scr && source ${fdt_addr_r}:board-${hook}; then
            echo "Sprout: board hook complete"
        else
            echo "Sprout: board hook ${hook} failed"
            exit 1
        fi
    fi
done
