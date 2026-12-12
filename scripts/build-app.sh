#!/bin/bash
# Local, ad hoc signed build. Assemble in a private system temp directory and install in dist/.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration=release
name=TinyShift
identifier=com.kyrieoakes.TinyShift
architectures=host
if [[ "$#" == 1 && "$1" == "--demo" ]]; then
    configuration=debug
    name=TinyShiftPreview
    identifier=com.kyrieoakes.TinyShift.preview
elif [[ "$#" == 1 && "$1" == "--universal" ]]; then
    architectures=universal
elif [[ "$#" != 0 ]]; then
    echo "Usage: $0 [--demo | --universal]" >&2
    exit 64
fi
art=Sources/BakeryScene/Resources/Art
target="dist/$name.app"
if [[ -L dist ]]; then
    echo "The output directory must not be a link." >&2
    exit 1
fi
if [[ -e "$target" || -L "$target" ]]; then
    existing=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist" 2>/dev/null || :)
    if [[ "$existing" != "$identifier" || -L "$target" ]]; then
        echo "Refusing to replace an unrelated app at $target." >&2
        exit 1
    fi
fi

build_args=(--configuration "$configuration")
if [[ "$architectures" == universal ]]; then build_args+=(--arch arm64 --arch x86_64); fi
swift build "${build_args[@]}" --product TinyShift
bin="$(swift build "${build_args[@]}" --show-bin-path)"
mkdir -p dist
# File providers on a synced Desktop may add FinderInfo to a new .app before
# signing finishes. Do not strip attributes from any user files or source assets.
tmp=$(mktemp -d "${TMPDIR:-/tmp}/TinyShift.package.XXXXXXXX")
app="$tmp/$name.app"
contents="$app/Contents"
icons="$tmp/AppIcon.iconset"
mkdir -p "$contents/MacOS" "$contents/Resources" "$icons"
/usr/bin/ditto --norsrc --noextattr "$bin/TinyShift" "$contents/MacOS/TinyShift"
# Only the staged executable is changed. The compiler output keeps its debug
# symbols for local diagnostics. Fail closed if a build-machine path remains.
if [[ "$configuration" == release ]]; then
    xcrun strip -S "$contents/MacOS/TinyShift"
    /bin/bash scripts/check-binary.sh "$contents/MacOS/TinyShift"
fi
cp -X Packaging/Info.plist "$contents/Info.plist"
if [[ "$configuration" == debug ]]; then
    /usr/bin/plutil -replace CFBundleIdentifier -string "$identifier" "$contents/Info.plist"
    /usr/bin/plutil -replace CFBundleDisplayName -string "$name" "$contents/Info.plist"
    /usr/bin/plutil -replace CFBundleName -string "$name" "$contents/Info.plist"
fi
/usr/bin/plutil -lint "$contents/Info.plist"
mkdir -p "$contents/Resources/Art" "$contents/Resources/Sound"
# Never sweep arbitrary files from the working directory into a shareable app.
resources=Sources/BakeryScene/Resources
while IFS= read -r relative; do
    [[ "$relative" =~ ^(Art/([a-zA-Z0-9]+\.png|Frames\.json)|Sound/[a-zA-Z0-9]+\.(wav|m4a))$ ]]
    source="$resources/$relative"
    [[ -f "$source" && ! -L "$source" && ! -L "$resources" && ! -L "$(dirname "$source")" ]]
    # The notification center resolves its custom sound by name in the main bundle.
    if [[ "$relative" == Sound/Completion.wav ]]; then relative=Completion.wav; fi
    cp -X "$source" "$contents/Resources/$relative"
done < Packaging/Assets.txt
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
