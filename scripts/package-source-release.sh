#!/usr/bin/env bash
set -euo pipefail

root="$(git rev-parse --show-toplevel)"
cd "$root"

version="$(awk -F ' = ' '
    $1 == "version" {
        gsub(/"/, "", $2)
        print $2
        exit
    }
' Cargo.toml)"

if [[ -z "$version" ]]; then
    echo "Could not read the package version from Cargo.toml." >&2
    exit 1
fi

output="${1:-dist/lot-$version-source.tar.gz}"
if [[ "$output" != /* ]]; then
    output="$root/$output"
fi

mkdir -p "$(dirname "$output")"
workspace="$(mktemp -d "${TMPDIR:-/tmp}/lot-source-release.XXXXXX")"
trap 'rm -rf "$workspace"' EXIT

stage="$workspace/lot-$version"
mkdir -p "$stage/.cargo"

# Git archives exclude repository metadata and retain the exact source revision.
git archive --format=tar HEAD | tar -x -C "$stage"

# Homebrew builds run without network access, so include every locked Cargo crate. Running from
# the staged root makes Cargo write a portable, relative `directory = "vendor"` configuration.
(
    cd "$stage"
    cargo vendor --locked vendor > .cargo/config.toml
)

tar -C "$workspace" -czf "$output" "lot-$version"
shasum -a 256 "$output" > "$output.sha256"

echo "Created $output"
