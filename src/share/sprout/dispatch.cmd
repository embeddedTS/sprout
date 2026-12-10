# The Standard Boot buffer has no public address. Reload it only for a hook.
setenv sprout_hook_board ${BOARD_NAME}
if test -z "${sprout_hook_board}"; then
    setenv sprout_hook_board ${board_name}
fi
# Compatibility with older embeddedTS environments that use board_name.
for sprout_model in 4100 4900 7100 7970 7990; do
    if test "${sprout_hook_board}" = "ts${sprout_model}"; then
        setenv sprout_hook_board TS-${sprout_model}
    fi
done
if test "${sprout_hook_board}" = TS-7100-Z; then
    setenv sprout_hook_board TS-7100
fi

setenv sprout_dtb_fallback
for sprout_hook in ${sprout_hooks}; do
    if test "${sprout_hook}" = "${sprout_hook_board}"; then
        echo "Sprout: board hook ${sprout_hook}"
        if load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} /boot/boot.scr && source ${fdt_addr_r}:board-${sprout_hook}; then
            echo "Sprout: board hook complete"
        else
            echo "Sprout: board hook ${sprout_hook} failed"
            exit 1
        fi
    fi
done
