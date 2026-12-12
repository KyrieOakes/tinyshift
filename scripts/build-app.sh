#!/bin/bash
# Local, ad hoc signed build. Assemble in a private system temp directory and install in dist/.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration=release
name=TinyShift
identifier=com.kyrieoakes.TinyShift
if [[ "$#" == 1 && "$1" == "--demo" ]]; then
    configuration=debug
    name=TinyShiftPreview
    identifier=com.kyrieoakes.TinyShift.preview
elif [[ "$#" != 0 ]]; then
    echo "Usage: $0 [--demo]" >&2
    exit 64
fi
art=Sources/BakeryScene/Resources/Art
target="dist/$name.app"
if [[ -e "$target" || -L "$target" ]]; then
    existing=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist" 2>/dev/null || :)
    if [[ "$existing" != "$identifier" || -L "$target" ]]; then
        echo "Refusing to replace an unrelated app at $target." >&2
        exit 1
    fi
fi

swift build --configuration "$configuration" --product TinyShift
bin="$(swift build --configuration "$configuration" --show-bin-path)"
mkdir -p dist
# File providers on a synced Desktop may add FinderInfo to a new .app before
# signing finishes. Do not strip attributes from any user files or source assets.
tmp=$(mktemp -d "${TMPDIR:-/tmp}/TinyShift.package.XXXXXXXX")
app="$tmp/$name.app"
contents="$app/Contents"
icons="$tmp/AppIcon.iconset"
mkdir -p "$contents/MacOS" "$contents/Resources" "$icons"
/usr/bin/ditto --norsrc --noextattr "$bin/TinyShift" "$contents/MacOS/TinyShift"
cp -X Packaging/Info.plist "$contents/Info.plist"
if [[ "$configuration" == debug ]]; then
    /usr/bin/plutil -replace CFBundleIdentifier -string "$identifier" "$contents/Info.plist"
    /usr/bin/plutil -replace CFBundleDisplayName -string "$name" "$contents/Info.plist"
    /usr/bin/plutil -replace CFBundleName -string "$name" "$contents/Info.plist"
fi
/usr/bin/plutil -lint "$contents/Info.plist"
mkdir -p "$contents/Resources/Art"
for source in "$art"/*.png "$art/Frames.json"; do
    # The first full-body walk sheet stays in the repository as an art reference.
    if [[ "$source" == "$art/Visitors.png" ]]; then continue; fi
    cp -X "$source" "$contents/Resources/Art/"
done
mkdir -p "$contents/Resources/Sound"
for source in Sources/BakeryScene/Resources/Sound/*.{wav,m4a}; do
    cp -X "$source" "$contents/Resources/Sound/"
done
for size in 16 32 128 256 512; do
    /usr/bin/sips -z "$size" "$size" "$art/AppIcon.png" --out "$icons/icon_${size}x${size}.png" >/dev/null
    twice=$((size*2))
    /usr/bin/sips -z "$twice" "$twice" "$art/AppIcon.png" --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns -o "$contents/Resources/AppIcon.icns" "$icons"
/usr/bin/codesign --force --sign - --timestamp=none "$app"
/usr/bin/codesign --verify --strict --verbose "$app"

# Keep the previous build recoverable if installation fails halfway.
if [[ -d "$target" ]]; then mv "$target" "$tmp/previous.app"; fi
if ! mv "$app" "$target"; then
    if [[ -d "$tmp/previous.app" ]]; then mv "$tmp/previous.app" "$target"; fi
    exit 1
fi
# Some cloud-synced folders attach Finder metadata again immediately after
# installation. Verify installed code and sealed resources as well as the
# strict check above on the unadorned bundle.
/usr/bin/codesign --verify --verbose "$target"
rm -r "$tmp"
echo "$PWD/$target"
