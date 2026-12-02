#!/bin/sh
# Builds MenuTest.app ON FreeBSD (pearOS) the way apps/finder-cocoa/build-bsd.sh builds the Finder: clang for x86_64-apple-macosx + ld64.lld, the open header tree of dyld/tools/sdk (SDK_WORK),
# text stubs of the frameworks (the symbols bind at run time to the Mac's frameworks in the shared cache).
#   sh build-bsd.sh OUTDIR      (the repositories of pearOS-bsd are expected as siblings of this repository's directory: ../../apps, ../../SDK, ../../QuartzCore, ../../darwinator)
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="${PEAR_TREE:-$(dirname "$(dirname "$H")")}"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$P/apps/controlcenter-cocoa"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT/o" "$OUT/fw"
[ -d "$OUT/ravyn" ] || { cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
clang $T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -O1 -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" -I"$P/QuartzCore/include" -I"$CC/compat" -include "$CC/compat/CCCompat.h" -DMT_OPEN_HEADERS -c "$H/MenuTest.m" -o "$OUT/o/MenuTest.o" 2>&1 | grep -E "error" -A3 | head -20
FW=""; for n in Foundation CoreFoundation CoreGraphics ApplicationServices AppKit; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$OUT/MenuTest" "$OUT"/o/*.o
mkdir -p "$OUT/MenuTest.app/Contents/MacOS"; cp "$OUT/MenuTest" "$OUT/MenuTest.app/Contents/MacOS/MenuTest"
printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleExecutable</key><string>MenuTest</string><key>CFBundleIdentifier</key><string>xyz.pearos.menutest</string><key>CFBundleName</key><string>MenuTest</string><key>CFBundlePackageType</key><string>APPL</string><key>NSPrincipalClass</key><string>NSApplication</string></dict></plist>\n' > "$OUT/MenuTest.app/Contents/Info.plist"
file "$OUT/MenuTest" | cut -c1-120
