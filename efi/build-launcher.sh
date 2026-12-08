#!/usr/bin/env bash
set -euo pipefail

if (( $# != 5 )); then
    echo "Usage: $0 BUILT_SHIM_DIR LIBFDT_SOURCE DTB_FIT OUTPUT_EFI NEXT_PAYLOAD" >&2
    exit 2
fi
shim=$(realpath "$1")
libfdt=$(realpath "$2")
fit=$(realpath "$3")
output=$4
source=$(dirname "$(realpath "$0")")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cross=${CROSS_COMPILE:-arm-linux-gnueabi-}
cc=${cross}gcc
cflags=(-Os -D__builtin_ms_va_list=__builtin_va_list -fpic -fshort-wchar -ffreestanding -fno-stack-protector -fno-strict-aliasing)
case $("$cc" -dumpmachine) in
    arm*) arch=arm; format=binary; cflags+=(-marm) ;;
    aarch64*) arch=aarch64; format=pei-aarch64-little; cflags+=(-mstrict-align) ;;
    *) echo "Unsupported EFI target: $("$cc" -dumpmachine)" >&2; exit 2 ;;
esac
python3 - "$fit" "$work/build_options.h" "$5" <<'PY'
from hashlib import sha256
from pathlib import Path
import sys

payload = sys.argv[3].replace("/", "\\")
if not payload.startswith("\\") or any(
    part in ("", ".", "..") for part in payload[1:].split("\\")
):
    sys.exit("NEXT_PAYLOAD must be an absolute EFI System Partition path")

digest = sha256(Path(sys.argv[1]).read_bytes()).digest()
digest_bytes = ", ".join(f"0x{byte:02x}" for byte in digest)
path_bytes = payload.encode("utf-16-le")
path_units = ", ".join(
    f"0x{int.from_bytes(path_bytes[i:i + 2], 'little'):04x}"
    for i in range(0, len(path_bytes), 2)
)
Path(sys.argv[2]).write_text(
    f"static const unsigned char expected_digest[] = {{{digest_bytes}}};\n"
    f"static CHAR16 next_payload[] = {{{path_units}, 0}};\n"
)
PY

"$cc" "${cflags[@]}" \
    -I"$shim/gnu-efi/inc" -I"$shim/gnu-efi/inc/$arch" -I"$libfdt" -I"$work" \
    -c "$source/dtboot.c" -o "$work/dtboot.o"
"$cc" "${cflags[@]}" -c "$source/memory.c" -o "$work/memory.o"
for name in fdt fdt_ro fdt_rw fdt_wip fdt_overlay fdt_addresses fdt_check; do
    "$cc" "${cflags[@]}" -I"$libfdt" -c "$libfdt/$name.c" -o "$work/$name.o"
done
"${cross}ld" -nostdlib -znocombreloc --hash-style=sysv -T "$shim/elf_${arch}_efi.lds" \
    -shared -Bsymbolic --defsym=EFI_SUBSYSTEM=0xa --no-undefined \
    "$shim/gnu-efi/$arch/gnuefi/crt0-efi-$arch.o" "$work/dtboot.o" "$work/memory.o" "$work"/fdt*.o \
    "$shim/gnu-efi/$arch/lib/libefi.a" "$shim/gnu-efi/$arch/gnuefi/libgnuefi.a" \
    --start-group "$shim/Cryptlib/OpenSSL/libopenssl.a" "$shim/lib/lib.a" \
    "$("$cc" -print-libgcc-file-name)" --end-group -o "$work/dtboot.so"
"${cross}objcopy" -D -j .text -j .sdata -j .data -j .data.ident -j .dynamic -j .rodata -j .dyn -j .dynstr -j .dynsym \
    -j '.rel*' -j .reloc -j .eh_frame --file-alignment 0x1000 --subsystem 10 -O "$format" "$work/dtboot.so" "$output"
"$shim/post-process-pe" "$output"
