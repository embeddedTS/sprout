# The Standard Boot buffer has no public address. Reload it only for a hook.
setenv hook_board ${BOARD_NAME}
if test -z "${hook_board}"; then
    setenv hook_board ${board_name}
fi
# Compatibility with older embeddedTS environments that use board_name.
for model in 4100 4900 7100 7970 7990; do
    if test "${hook_board}" = "ts${model}"; then
        setenv hook_board TS-${model}
    fi
done
if test "${hook_board}" = TS-7100-Z; then
    setenv hook_board TS-7100
fi

for hook in @BOARDS@; do
    if test "${hook}" = "${hook_board}"; then
        echo "Sprout: board hook ${hook}"
        if load ${devtype} ${devnum}:${distro_bootpart} ${fdt_addr_r} /boot/boot.scr && source ${fdt_addr_r}:board-${hook}; then
            echo "Sprout: board hook complete"
        else
            echo "Sprout: board hook ${hook} failed"
            exit 1
        fi
    fi
done
