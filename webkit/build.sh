#!/bin/sh
# Builds the WebKit probes as x86_64 Mach-O programs.  No SDK: only libSystem (libSystem.tbd), the rest is dlopen'ed.
#   sh webkit/build.sh [OUTDIR]      CLANG / LD64 override the tools
set -e
D=$(cd "$(dirname "$0")" && pwd); O=${1:-$D/out}; mkdir -p "$O"
CLANG=${CLANG:-clang}
LD64=${LD64:-$(command -v ld64.lld || command -v ld64.lld21 || ls /usr/lib/llvm-*/bin/ld64.lld 2>/dev/null | tail -1)}
[ -n "$LD64" ] || { echo "no ld64.lld" >&2; exit 1; }
F="--target=x86_64-apple-macosx14.0 -nostdlib -fno-builtin"
L="-arch x86_64 -platform_version macos 14.0 14.0"
for p in jsc wkview interpose kern dl gai xpcdump thr; do $CLANG $F -c "$D/$p.c" -o "$O/$p.o"; done
$CLANG $F -c "$D/calayerhost/dltest.c" -o "$O/dltest.o"
$LD64 $L -o "$O/jsc" "$O/jsc.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/kern" "$O/kern.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/dl" "$O/dl.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/gai" "$O/gai.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/xpcdump" "$O/xpcdump.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/wkview" "$O/wkview.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/thr" "$O/thr.o" "$D/libSystem.tbd"
$LD64 $L -dylib -o "$O/interpose.dylib" "$O/interpose.o" "$D/libSystem.tbd"
$LD64 $L -o "$O/dltest" "$O/dltest.o" "$D/libSystem.tbd"
echo "built in $O"
