#!/bin/bash
set -euo pipefail

fixture="$1"
mkdir -p "$fixture/MerchantMultiRemove" "$fixture/docs"
cp -R build-app.sh Resources "$fixture/"
cp docs/logo.jpeg "$fixture/docs/"
cp MerchantMultiRemove/MerchantMultiRemove.json "$fixture/MerchantMultiRemove/"
cd "$fixture"

export app="Slay the Spire 2 Trainer.app"
export archive="Slay-the-Spire-2-Trainer-Mac.zip"
mkdir -p "$app/Contents/MacOS"
echo old > "$app/Contents/MacOS/Trainer"
echo old > "$archive"

test_dotnet() {
    local output="$6/bin/MerchantMultiRemove/release"
    mkdir -p "$output"
    touch "$output/MerchantMultiRemove.dll"
}
swiftc() { echo new > "${!#}"; }
codesign() {
    if [[ $1 == --verify ]]; then
        echo verify >> events
        [[ ${FAIL_VERIFY:-0} == 0 ]]
    fi
}
ditto() {
    [[ ${FAIL_ARCHIVE:-0} == 0 ]] || return 1
    /usr/bin/ditto "$@"
}
mv() {
    if [[ $1 == -fh && ${FAIL_PUBLISH_ARCHIVE:-0} != 0 ]]; then
        return 1
    fi
    /bin/mv "$@"
}
swift() {
    [[ ${!#} == local.sts2.trainer ]]
    grep -qx old "$app/Contents/MacOS/Trainer"
    echo quit >> events
    [[ ${FAIL_QUIT:-0} == 0 ]]
}
open() {
    [[ $1 == -n && $2 == "$PWD/$app" ]]
    grep -qx new "$2/Contents/MacOS/Trainer"
    [[ -s "$2/Contents/Resources/AppIcon.icns" ]]
    [[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$2/Contents/Info.plist") =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
    unzip -p "$archive" "$app/Contents/MacOS/Trainer" | grep -qx new
    echo open >> events
}
export DOTNET=test_dotnet
export -f test_dotnet swiftc codesign ditto mv swift open

if FAIL_VERIFY=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded with an invalid signature." >&2
    exit 1
fi
diff -u <(printf 'verify\n') events
grep -qx old "$app/Contents/MacOS/Trainer"
grep -qx old "$archive"

if FAIL_ARCHIVE=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded when the ZIP could not be created." >&2
    exit 1
fi
diff -u <(printf 'verify\nverify\n') events
grep -qx old "$app/Contents/MacOS/Trainer"
grep -qx old "$archive"

if FAIL_QUIT=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded when the old trainer could not quit." >&2
    exit 1
fi
diff -u <(printf 'verify\nverify\nverify\nquit\n') events
grep -qx old "$app/Contents/MacOS/Trainer"
grep -qx old "$archive"

if FAIL_PUBLISH_ARCHIVE=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded when the ZIP could not be moved into place." >&2
    exit 1
fi
diff -u <(printf 'verify\nverify\nverify\nquit\nverify\nquit\n') events
grep -qx old "$app/Contents/MacOS/Trainer"
grep -qx old "$archive"

./build-app.sh
diff -u <(printf 'verify\nverify\nverify\nquit\nverify\nquit\nverify\nquit\nopen\n') events
echo "Build lifecycle tests passed."
