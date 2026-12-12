#!/bin/bash
# One unsigned, unnotarized per-user beta PKG from a clean commit. Never install or upload.
set -euo pipefail
umask 022
if [[ $# -gt 1 || "${1:-}" == -* ]]; then
  echo "Usage: $0 [output-directory]" >&2
  exit 64
fi
out=${1:-}
if [[ -n "$out" && "$out" != /* ]]; then out="$PWD/$out"; fi
cd "$(dirname "$0")/.."
root=$(pwd -P)
out=${out:-"$root/dist"}
python=${PYTHON:-python3}
revision=$(git rev-parse --verify HEAD)
if [[ -n "$(git status --porcelain --untracked-files=normal)" ]]; then
  echo "请先检查并提交预期改动，打包只读取干净的 Git 提交。" >&2
  exit 1
fi

stage=$(mktemp -d "${TMPDIR:-/tmp}/TinyShift.release.XXXXXXXX")
trap '/bin/rm -r "$stage"' EXIT
mkdir "$stage/src" "$stage/hooks" "$stage/resources" "$stage/product"
git archive --format=tar "$revision" | /usr/bin/tar -xf - -C "$stage/src"
cd "$stage/src"
version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw Packaging/Info.plist)
build=$(/usr/bin/plutil -extract CFBundleVersion raw Packaging/Info.plist)
minimum=$(/usr/bin/plutil -extract LSMinimumSystemVersion raw Packaging/Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build" =~ ^[1-9][0-9]*$ ]]
[[ "$minimum" =~ ^[0-9]+\.[0-9]+$ ]]
name=TinyShift-$version-$build.pkg
if [[ -L "$out" || -e "$out/$name" || -L "$out/$name" ]]; then
  echo "目标目录为链接或本构建已存在。请检查版本号和输出位置。" >&2
  exit 1
fi
echo "TinyShift $version ($build) · $revision · macOS $minimum+ · arm64 + x86_64 · 未公证内测"
(cd "$root" && "$python" scripts/check_privacy.py)
"$python" scripts/check_assets.py
swift test
/bin/bash scripts/build-app.sh --universal

# Both slices have the same minimum OS as the application. The helper only
# runs before installation and is never copied into the installed app.
for cpu in arm64 x86_64; do
  xcrun swiftc -O -parse-as-library -target "$cpu-apple-macos$minimum" \
    Packaging/Preflight.swift Packaging/InstallerMain.swift -o "$stage/check-$cpu"
done
xcrun lipo -create "$stage/check-arm64" "$stage/check-x86_64" -output "$stage/hooks/check"
xcrun strip -S "$stage/hooks/check"
/usr/bin/codesign --force --sign - --timestamp=none "$stage/hooks/check"
render() {
  /usr/bin/sed -e "s/@VERSION@/$version/g;s/@BUILD@/$build/g;s/@MINIMUM@/$minimum/g" \
    "Packaging/$1" > "$stage/$2"
}
render Distribution.xml distribution.xml
render Welcome.html resources/Welcome.html
render Conclusion.html resources/Conclusion.html
render preinstall hooks/preinstall
chmod 755 "$stage/hooks/preinstall"

/usr/bin/pkgbuild --root dist --component-plist Packaging/Components.plist \
  --identifier com.kyrieoakes.TinyShift.pkg --version "$build" --ownership recommended \
  --install-location /Applications --scripts "$stage/hooks" "$stage/TinyShift.pkg"
/usr/bin/productbuild --distribution "$stage/distribution.xml" --package-path "$stage" \
  --resources "$stage/resources" "$stage/unsigned.pkg"

# pkgbuild/productbuild can include the local username in XAR, and AppleDouble
# metadata in both cpio streams. Only repack our own, freshly built unsigned
# beta. Do not modify xattrs on user files or on the signed .app.
/usr/bin/xar -xf "$stage/unsigned.pkg" -C "$stage/product"
component="$stage/product/TinyShift.pkg"
/usr/bin/lsbom "$component/Bom" | /usr/bin/grep -v '/\._' > "$stage/files.txt"
/usr/bin/mkbom -i "$stage/files.txt" "$component/Bom"
count=$(wc -l < "$stage/files.txt" | tr -d ' ')
/usr/bin/sed -i '' -E "s/numberOfFiles=\"[0-9]+\"/numberOfFiles=\"$count\"/" "$component/PackageInfo"
archive_tree() {
  /usr/bin/tar --format odc --no-mac-metadata --no-xattrs --no-acls --no-fflags \
    --uid 0 --gid 0 -czf "$component/$1" -C "$2" .
}
archive_tree Payload "$stage/src/dist"
archive_tree Scripts "$stage/hooks"
pkg="$stage/$name"
(cd "$stage/product" && /usr/bin/xar --distribution --compression=none \
  --toc-cksum=sha256 --file-cksum=sha256 -cf "$pkg" Distribution Resources TinyShift.pkg)

"$python" scripts/check_package.py "$pkg" dist/TinyShift.app "$stage/hooks"
xcrun swiftc -parse-as-library Packaging/Preflight.swift Tests/Packaging/PreflightTests.swift \
  -o "$stage/test-preflight"
"$stage/test-preflight" "$PWD/dist/TinyShift.app"
[[ "$(/usr/sbin/installer -dominfo -pkg "$pkg")" == CurrentUserHomeDirectory ]]
/usr/sbin/installer -showChoicesXML -pkg "$pkg" -target CurrentUserHomeDirectory > "$stage/choices.plist"
[[ "$(/usr/bin/plutil -extract 0.childItems.0.choiceIdentifier raw "$stage/choices.plist")" == tinyshift ]]
[[ "$(/usr/bin/plutil -extract 0.childItems.0.choiceIsSelected raw "$stage/choices.plist")" == 1 ]]
assess() {
  local status=0
  /usr/sbin/spctl --assess --no-cache --ignore-cache --type "$1" --verbose=2 "$2" || status=$?
  echo "Gatekeeper $1 · exit ${status}（未公证内测，预期不受信任）"
}
assess execute dist/TinyShift.app
assess install "$pkg"

# Publish only the verified artifact, never the component or expanded files.
cd "$root"
[[ "$(git rev-parse HEAD)" == "$revision" && -z "$(git status --porcelain)" ]]
mkdir -p "$out"
cp -Xn "$pkg" "$out/$name"
cmp "$pkg" "$out/$name"
(cd "$out" && /usr/bin/shasum -a 256 "$name")
echo "完成 · 未公证内测 · $out/$name"
