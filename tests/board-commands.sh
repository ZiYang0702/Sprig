#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/sprig-commands.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
swiftc -module-cache-path "${CLANG_MODULE_CACHE_PATH:-$work/cache}" \
    native/BoardStore.swift native/BoardCommands.swift tests/BoardCommandsTests.swift -o "$work/check"
"$work/check" "$work"
