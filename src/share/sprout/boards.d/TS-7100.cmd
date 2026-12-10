if test -n "${io_model}"; then
    setexpr sprout_io_model fmt %d ${io_model}
    setenv fdtfile imx6ul-ts7100-${sprout_io_model}.dtb
fi
