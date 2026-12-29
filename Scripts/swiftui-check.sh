#!/bin/zsh
# Builds ComponentKit (and the catalog) on v57/SwiftUI's AppKit backend, the way ../SwiftUI/Ports/Component does,
# from a checkout of this repo instead of the port's snapshot.
#
#   Scripts/swiftui-check.sh [-c <Component checkout>] [-k]
#     -c  the checkout to build (default: this script's)
#     -k  ComponentKit only, not the catalog
#
# The package is written to ~/Developer/Builds/size/swiftui-check/<checkout key> (sources linked, not copied) and builds
# into a build-lease.py swiftpm instance of ../SwiftUI/Ports/Component of its own (cached per checkout).
set -u
here=${0:A:h}
component=${here:h}
product=Component
while getopts c:k opt; do
  case $opt in
    c) component=${OPTARG:A} ;;
    k) product=ComponentKit ;;
    *) exit 64 ;;
  esac
done
swiftui=$HOME/Developer/v57/SwiftUI
port=$swiftui/Ports/Component
pkg=$HOME/Developer/Builds/size/swiftui-check/${${component:h}//\//-}
mkdir -p $pkg/src
ln -sfn $component/Sources $pkg/src/Sources
# The port builds the catalog as one module, src/Component: the ComponentApp library's files and the entry point
# without its `import ComponentApp`.
rm -rf "${pkg:?}/src/Component" && mkdir -p $pkg/src/Component
for f in $component/App/Sources/ComponentApp/*; do ln -sfn $f $pkg/src/Component/${f:t}; done
grep -vx 'import ComponentApp' $component/App/Sources/Component/ComponentMain.swift > $pkg/src/Component/ComponentMain.swift
ln -sfn $port/Tests $pkg/Tests
# The kit's own dependencies, which the port's manifest leaves out: ../Platform's libraries and ComponentSound.
platform=$HOME/Developer/v57/Platform
sed -e "s|path: \"../..\")\]|path: \"$swiftui\"), .package(path: \"$platform\")]|" \
  -e '/name: "ComponentKit", dependencies/s|\[|["ComponentSound", .product(name: "PlatformLanguages", package: "Platform"), .product(name: "PlatformSound", package: "Platform"), |' \
  -e 's|^  targets: \[|  targets: [.target(name: "ComponentSound", path: "src/Sources/ComponentSound"),|' \
  $port/Package.swift > $pkg/Package.swift
[[ -f $port/Package.resolved ]] && cp $port/Package.resolved $pkg/
cache=$HOME/Developer/Builds/size/.swiftpm-${${component:h}//\//-}
if [[ -f $cache && -d $(<$cache) ]]; then scratch=$(<$cache)
else scratch=$(cd $port && ~/.claude/hooks/build-lease.py path swiftpm $port --another) || exit 1; print $scratch > $cache; fi
cd $pkg
target=(--product $product)
[[ $product == ComponentKit ]] && target=(--target ComponentKit)
# QRScan imports ScreenCaptureKit on the Mac, whose SwiftUI cross-import overlay doesn't build against this SwiftUI.
BUILD_LEASE_OFF=1 swift build --scratch-path $scratch $target -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays 2>&1 | tee $pkg/build.log | grep -E 'error:|Compiling|Build complete' | grep -v Compiling
exit ${pipestatus[1]}
