#!/bin/bash
set -euo pipefail

fixture="$1"
mkdir -p "$fixture/MerchantMultiRemove"
cp -R build-app.sh logo.jpeg Resources "$fixture/"
cp MerchantMultiRemove/MerchantMultiRemove.json "$fixture/MerchantMultiRemove/"
cd "$fixture"

export app="Slay the Spire 2 Trainer.app"
mkdir -p "$app/Contents/MacOS"
echo old > "$app/Contents/MacOS/Trainer"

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
swift() {
    [[ ${!#} == local.sts2.trainer ]]
    grep -qx old "$app/Contents/MacOS/Trainer"
    echo quit >> events
    [[ ${FAIL_QUIT:-0} == 0 ]]
}
open() {
    [[ $1 == -n && $2 == "$PWD/$app" ]]
    grep -qx new "$2/Contents/MacOS/Trainer"
    echo open >> events
}
export DOTNET=test_dotnet
export -f test_dotnet swiftc codesign swift open

if FAIL_VERIFY=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded with an invalid signature." >&2
    exit 1
fi
diff -u <(printf 'verify\n') events
grep -qx old "$app/Contents/MacOS/Trainer"

if FAIL_QUIT=1 ./build-app.sh; then
    echo "Build unexpectedly succeeded when the old trainer could not quit." >&2
    exit 1
fi
diff -u <(printf 'verify\nverify\nquit\n') events
grep -qx old "$app/Contents/MacOS/Trainer"

./build-app.sh
diff -u <(printf 'verify\nverify\nquit\nverify\nquit\nopen\n') events
echo "Build lifecycle tests passed."
