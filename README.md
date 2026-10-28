# Sprout

Sprout installs platform boot files for embeddedTS systems. The legacy
`sprout install VERSION` interface remains available. The opt-in ARM64 UKI backend
builds a stable base UKI and a separately signed hardware customization addon.

## UKI prototype requirements

Debian 13 / systemd 257 or newer, `systemd-ukify`, `systemd-boot-efi`,
`device-tree-compiler`, `sbsigntool`, and Python 3.11+. The current default stubs
are ARM64. Firmware must support EFI, supply a DT with a root `compatible`, and
provide any required hardware fixups via `EFI_DT_FIXUP_PROTOCOL`. U-Boot can
provide these interfaces. EFI Secure Boot must be provisioned separately with
the signing certificate trusted in db; signing alone does not enable enforcement.

Install the package with `dpkg-buildpackage -A -us -uc` and install the resulting
`sprout_*_all.deb`. The UKI backend is disabled by default.

## Configure

Create `/etc/kernel/cmdline` with the complete kernel command line. Set
`/etc/kernel/install.conf` to avoid competing UKI/initrd generators when using
Debian's initramfs-tools (which generates the initrd before Sprout runs):

```ini
layout=other
initrd_generator=none
uki_generator=none
```

Edit `/etc/sprout/uki.toml`:

```toml
enabled = true
boot_root = "/boot/efi"
private_key = "/etc/sprout/keys/db.key"
certificate = "/etc/sprout/keys/db.crt"
```

Mount the ESP at `boot_root`. Provision keys locally, restrict private-key
permissions, and do not include a release private key in distributed images.
For an explicit unsigned development test only, omit both key settings and set
`allow_unsigned = true`. A configured but missing/broken key never falls back
to unsigned output.

List the base board DTBs in `/etc/sprout/dtbs.list`, one absolute path per line:

```text
/usr/lib/linux-image-{version}/vendor/board-a.dtb
/usr/lib/linux-image-{version}/vendor/board-b.dtb
```

Every listed DTB goes into its own base UKI `.dtbauto` section using
`ukify --devicetree-auto`. Selection matches **only the first** root compatible,
just like systemd-stub; duplicate first-compatible values or no match are errors.
For offline image creation set `compatible = "vendor,board-a"` in uki.toml;
on a device it is read from `/sys/firmware/devicetree/base/compatible`.

Keep independent DTBO files in `/etc/sprout/overlays/`, and list them in
`/etc/sprout/overlays.list` in the exact desired application order:

```text
/etc/sprout/overlays/carrier.dtbo
/etc/sprout/overlays/display.dtbo
```

Blank lines and full-line comments are ignored. Paths are literal, not shell
expressions or globs. `{version}` is expanded in both lists. Overlays may not
change the first root compatible. An empty overlay list creates no addon.

## Install and regenerate

```sh
kernel-install add "$version" "/boot/vmlinuz-$version" "/boot/initrd.img-$version"
# Equivalent explicit Sprout entry point:
sprout uki-install "$version"
# After edits to DTBs, overlays or configuration, regenerate installed kernels:
sprout uki-refresh
```

The Debian kernel postinst and initramfs post-update hooks invoke kernel-install.
The `95-sprout.install` plugin builds the base from the kernel, initrd, command
line, os-release and all board DTBs. It then merges the platform's matching DTB
with the configured overlays using `fdtoverlay` and packages that complete tree
in a small addon `.dtbauto` section. The board match also prevents loading that
addon on a different board. Both artifacts contain `.uname` and are signed
separately with the configured key. The embedded kernel is also signed with
that key because U-Boot verifies it again when the stub calls LoadImage;
trusting only the outer UKI is insufficient in that flow. `sbverify` checks each signature before
publication. The original DTBs, DTBOs and lists are never modified.

Source contents are hashed on every invocation, including kernel, initrds,
DTBs, DTBOs, ordered lists, stub, configuration and certificate. Overlay-only
changes reuse the exact installed base UKI bytes. Changed inputs generate a new
payload name and addon directory; a boot-loader-specification entry is switched
only after the complete generation has been built and verified. Failed merge or
signing leaves the previous boot generation selected. A lock serializes installs.
Old generations are retained for recovery, so manage ESP space explicitly.
`kernel-install remove` removes the selector, but retains those recovery files.

For automatic regeneration after editing the conventional files/directories:

```sh
systemctl enable --now sprout-uki-refresh.path
```

This watches uki.toml, both lists, and the immediate contents of
`/etc/sprout/dtbs/` and `/etc/sprout/overlays/`. It is not recursive. If inputs
live elsewhere, add appropriate `PathChanged=` entries in a systemd drop-in or
invoke `sprout uki-refresh` after updates. Kernel package and initramfs updates
already trigger regeneration through their hooks. Check failed refresh services
with `systemctl status sprout-uki-refresh.service`.

## Boot and security boundaries

Output is `/boot/efi/EFI/Linux/sprout-VERSION-GENERATION.efi` plus
`NAME.efi.extra.d/50-sprout-dtb.addon.efi`. Select the generated loader entry
with a compatible boot manager, or point firmware directly at the UKI. When
copying/renaming a UKI, copy/rename its adjacent `.extra.d` directory too.

Systemd 257 installs the selected base DTB and then the addon DTB. This is a
**complete-tree replacement**, not native DTBO addon support. `make_addon()` is
the isolated merge backend that can later be replaced without changing the
configuration or kernel-install interface.

Stock systemd-stub ignores missing, incompatible or rejected addons. Therefore
this prototype provides transactional **installation**, not fail-closed boot
policy requiring a particular addon. It also does not enforce rollback
protection or bind an addon cryptographically to one exact base UKI (`.uname`
only binds the kernel version). Firmware fixups occur after loading the signed
DT data. TPM measurement/attestation of the final fixed-up tree is separate work;
no TPM or attestation guarantee is made by this prototype.

References: [systemd-stub 257](https://www.freedesktop.org/software/systemd/man/257/systemd-stub.html),
[ukify 257](https://www.freedesktop.org/software/systemd/man/257/ukify.html).

## Validation

`python3 tests/test_uki.py -v` uses real ukify, fdtoverlay, sbsign and sbverify,
including ordering, source changes, base reuse, missing matches/keys, failed
merges/signing, and removing all overlays. Install `python3-pefile` and OpenSSL
in addition to the runtime dependencies. An ARM64 stub can be installed on an
amd64 test host using Debian multiarch.

The distro-seed EFI experiment includes `scripts/test-sprout-uki.sh`, which
builds this package, invokes kernel-install with a real ARM64 kernel/initrd,
builds and signs both artifacts, and boots QEMU through U-Boot EFI. The supplied
overlay changes the Linux machine model to prove the addon was used.
