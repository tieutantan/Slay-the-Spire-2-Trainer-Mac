#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

if (( $# > 1 )) || [[ -n ${1:-} && ${1:-} != --app-only ]]; then
    echo "Usage: $0 [--app-only]" >&2
    exit 2
fi

staging="$(mktemp -d "${TMPDIR:-/tmp}/sts2-trainer-tests.XXXXXX")"
trap 'rm -rf "$staging"' EXIT
arch="$(uname -m)"
swift_args=(-target "$arch-apple-macos14.0" -module-cache-path "$PWD/.swift-module-cache")

bash -n build-app.sh
bash Tests/BuildAppTests.sh "$staging/build"
python3 Tests/ReleaseTests.py
swiftc "${swift_args[@]}" -typecheck Sources/*.swift
swiftc "${swift_args[@]}" Sources/{TrainerFiles,TrainerLanguage,LiveGoldModel,OpeningEnergySetting,CardToggleSettings}.swift \
    Tests/*.swift -o "$staging/app-tests"
"$staging/app-tests"

if [[ ${1:-} == --app-only ]]; then
    exit 0
fi

game_app="${STS2_APP:-$HOME/Library/Application Support/Steam/steamapps/common/Slay the Spire 2/SlayTheSpire2.app}"
game_data="$game_app/Contents/Resources/data_sts2_macos_$arch"
if [[ ! -f "$game_data/sts2.dll" ]]; then
    echo "Game assemblies not found. Set STS2_APP to the installed SlayTheSpire2.app." >&2
    exit 1
fi
if ! command -v "${DOTNET:-dotnet}" >/dev/null; then
    echo ".NET SDK 9 is required for mod tests. Install it or set DOTNET to the dotnet executable." >&2
    exit 1
fi
"${DOTNET:-dotnet}" run --project Tests/Mod/Trainer.Tests.csproj -c Release \
    --artifacts-path "$staging/dotnet" -p:UseSharedCompilation=false "-p:GameData=$game_data" -- "$game_data"
