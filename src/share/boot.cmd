# Run with source ${fit_addr}#boot. Firmware supplies fdtfile and, when
# available, an ordered list of FIT overlay configurations in sprout_overlays.
if test -z "${fit_addr}" || test -z "${fdtfile}"; then
    echo "Sprout: FIT address and fdtfile are required"
    exit 1
fi
if setexpr sprout_board gsub '[.]dtb$' '' "${fdtfile}"; then
    setenv sprout_config conf-${sprout_board}
else
    setenv sprout_config conf-${fdtfile}
fi
for sprout_overlay in ${sprout_overlays}; do
    setenv sprout_config "${sprout_config}#${sprout_overlay}"
done
if test -n "${devtype}" && test -n "${devnum}" && test -n "${distro_bootpart}"; then
    if part uuid ${devtype} ${devnum}:${distro_bootpart} sprout_root; then
        setenv bootargs "console=${console} root=PARTUUID=${sprout_root} rootwait rw"
    else
        echo "Sprout: cannot identify boot partition"
        exit 1
    fi
fi
echo "Sprout: booting ${sprout_config}"
bootm "${fit_addr}#${sprout_config}"
