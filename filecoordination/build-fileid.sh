#!/bin/sh
# Builds fileid.c as an x86_64 Mach-O on any host with clang + ld64.lld (no SDK): sh build-fileid.sh OUTDIR  -> OUTDIR/fileid
# DARWINATOR = a darwinator checkout (tests/macho-toolchain has the libSystem text stub), default ../../../darwinator
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; D="${DARWINATOR:-$(dirname "$(dirname "$H")")/darwinator}"
LD=$(ls /usr/local/llvm*/bin/ld64.lld /usr/lib/llvm-*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT"
clang --target=x86_64-apple-macosx14.0 -nostdinc -ffreestanding -Wall -O1 -c "$H/fileid.c" -o "$OUT/fileid.o"
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -L"$D/tests/macho-toolchain" -lSystem -o "$OUT/fileid" "$OUT/fileid.o"
