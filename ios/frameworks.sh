#!/bin/bash
set -euo pipefail
work=$1
sdk=$2
arch=$3
src="$work/$sdk-$arch"
if [ "$sdk" = iphoneos ]; then
  triple="$arch-apple-ios18.0"
  slice=ios-arm64
  platform=iPhoneOS
else
  triple="$arch-apple-ios18.0-simulator"
  slice=ios-arm64_x86_64-simulator
  platform=iPhoneSimulator
fi
sdkroot=$(xcrun --sdk "$sdk" --show-sdk-path)
cd "$src"
# The config is checksum-pinned input plus this recipe's toolchain overrides.
# shellcheck source=/dev/null
. ./config.sh
: "${static_ext:?missing static extension list}"
archives=()
for ext in $static_ext; do archives+=("lib/auto/$ext/${ext##*/}.a"); done
# some packages in ext/ are just stubs and do not generate objects
# (I'm looking at you, PerlIO-scalar)
actual_archives=()
for f in "${archives[@]}"; do [[ -e "$f" ]] && actual_archives+=("$f"); done
: <ext.libs
for name in perl perlA perlB perlC perl5_embed; do
  framework="$work/frameworks/$sdk-$arch/$name.framework"
  mkdir -p "$framework"
  # Match Perl's link rule: ext.libs contains the static extensions' linker flags.
  # shellcheck disable=SC2046
  if [ "$name" = perl5_embed ]; then
    # no perlmain.o in the embedding framework, so we need -Wl,-all_load
    nice -n 15 clang -dynamiclib -undefined error -fstack-protector-strong -target "$triple" -isysroot "$sdkroot" \
      -F"$work/deps/ios_system.xcframework/$slice" -framework ios_system \
      -Wl,-install_name,"@rpath/$name.framework/$name" \
	  -Wl,-all_load \
      -o "$framework/$name" "${actual_archives[@]}" libperl.a $(cat ext.libs)
  else
    nice -n 15 clang -dynamiclib -undefined error -fstack-protector-strong -target "$triple" -isysroot "$sdkroot" \
      -F"$work/deps/ios_system.xcframework/$slice" -framework ios_system \
      -Wl,-install_name,"@rpath/$name.framework/$name" \
      -o "$framework/$name" perlmain.o "${actual_archives[@]}" libperl.a $(cat ext.libs)
  fi
  cat >"$framework/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundleIdentifier</key><string>org.perl.$name</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>5.34.0</string>
<key>MinimumOSVersion</key><string>14.0</string>
<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
</dict></plist>
PLIST
  # headers and modulemap for the perl5_embed framework
  if [[ $name == "perl5_embed" ]]; then
set -x
    mkdir "$framework/Headers"
    cp "$work/$sdk-$arch"/*.h "$framework/Headers"
    cp "$work/deps"/*.h "$framework/Headers"
    mkdir "$framework/Modules"
set +x
    cat >"$framework/Modules/module.modulemap" <<MMAP
module MyLibrary {
    header "EXTERN.h"
    header "perl.h"
    header "XSUB.h"
    export *
}
MMAP
  fi
done
