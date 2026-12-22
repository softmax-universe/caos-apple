#!/usr/bin/env bash
# Runs inside swift-mac/image (via its /worker). Cross-compiles every app
# under `apps` (bound) for arm64 macOS against the unpacked SDK (`sdk`,
# bound), and writes a result tree to /cas/out:
#   build.log            everything below, always
#   <App>.app/           the bundle (get it to a Mac with sendme-export,
#                        which sends a tree as a tar so modes survive)
# One app failing does not stop the others.
set -uo pipefail
OUT=/tmp/out
mkdir -p "$OUT"
exec > >(tee "$OUT/build.log") 2>&1
trap 'caos put "$OUT" /cas/out' EXIT

TARGET=arm64-apple-macosx15.0
MIN_OS=15.0

echo "== toolchain"
swiftc --version 2>&1 | grep -v 'libc not found'
# Upstream lld (image/flake.nix): the toolchain's own refuses macOS.
ld64.lld --version

echo "== inputs"
# Inputs must arrive whole, or the build means nothing: fail the run (and so
# do not cache it) if either fetch fails.
caos get -r /cas/args/apps || { echo "fetching apps failed"; exit 1; }
# The SDK is ONE blob (the tarball), unpacked here: tens of thousands of
# files fetched one by one from caos exhausts the worker's ports.
caos get /cas/args/sdk || { echo "fetching the SDK tarball failed"; exit 1; }
mkdir -p /tmp/sdk
# (macOS tar records file flags as SCHILY.fflags; GNU tar warns per file.)
time tar --warning=no-unknown-keyword -C /tmp/sdk -xf /cas/args/sdk \
  || { echo "unpacking the SDK failed"; exit 1; }
SDK=$(ls -d /tmp/sdk/MacOSX*.sdk | head -1)
echo "SDK: $SDK"

# A resource dir for Darwin. The swift.org LINUX toolchain's lib/swift carries
# Linux builds of system modules (dispatch, os, Block, CoreFoundation, ...)
# whose module maps clash with the SDK's real ones ("redefinition of module
# 'Dispatch'"). Mirror lib/swift as symlinks, minus those.
TC=$(dirname "$(dirname "$(readlink -f /bin/swiftc)")")
RES=/tmp/resource-darwin
mkdir -p "$RES"
for e in "$TC"/lib/swift/*; do
  case $(basename "$e") in
    dispatch|os|Block|CoreFoundation|_foundation_unicode|_FoundationCShims|linux) ;;
    *) ln -s "$e" "$RES/" ;;
  esac
done
echo "resource dir: $(ls "$RES" | tr '\n' ' ')"
echo "left out:     $(ls "$TC/lib/swift" | grep -xE 'dispatch|os|Block|CoreFoundation|_foundation_unicode|_FoundationCShims|linux' | tr '\n' ' ')"
RT=()
if [ -e /cas/args/rt ]; then
  caos get /cas/args/rt
  RT=(-Xlinker /cas/args/rt)
  echo "using libclang_rt.osx.a from the Mac"
fi

status=0
shopt -s nullglob
for dir in /cas/args/apps/*/; do
  app=$(basename "$dir")
  echo
  echo "== $app"
  work=/tmp/build/$app
  mkdir -p "$work"
  if swiftc \
      -target "$TARGET" \
      -sdk "$SDK" \
      -resource-dir "$RES" \
      -O -parse-as-library \
      -module-name "$app" \
      -use-ld=lld \
      -Xlinker -dead_strip \
      "${RT[@]}" \
      "$dir"/*.swift \
      -o "$work/$app" > "$work/swiftc.log" 2>&1; then
    head -c 20000 "$work/swiftc.log"
    bundle="$OUT/$app.app"
    mkdir -p "$bundle/Contents/MacOS"
    cp "$work/$app" "$bundle/Contents/MacOS/$app"
    printf 'APPL????' > "$bundle/Contents/PkgInfo"
    cat > "$bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>$app</string>
  <key>CFBundleIdentifier</key><string>dev.caos.experiment.$app</string>
  <key>CFBundleName</key><string>$app</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
    file "$bundle/Contents/MacOS/$app"
    echo "OK: $app.app"
  else
    # The first errors are the cause; the rest repeat them per module.
    grep -v 'SCHILY' "$work/swiftc.log" | head -120
    echo "... ($(wc -l < "$work/swiftc.log") lines; whole log in $app.swiftc.log)"
    cp "$work/swiftc.log" "$OUT/$app.swiftc.log"
    echo "FAILED: $app"
    status=1
  fi
done
echo
echo "== done (status $status)"
