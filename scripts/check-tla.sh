#!/usr/bin/env bash
# Runs TLC on every TLA+ specification in specs/tla/.
# Set TLA2TOOLS_JAR=/path/to/tla2tools.jar or put `tlc` on PATH.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
specs_dir="$root/specs/tla"

find_tlc() {
    if [ -n "${TLA2TOOLS_JAR:-}" ] && [ -f "$TLA2TOOLS_JAR" ]; then
        echo "jar:$TLA2TOOLS_JAR"
        return 0
    fi
    if command -v tlc >/dev/null 2>&1; then
        echo "bin:tlc"
        return 0
    fi
    for candidate in \
        "$root/target/tools/tla2tools.jar" \
        "/opt/homebrew/share/tla2tools/tla2tools.jar" \
        "/usr/local/share/tla2tools/tla2tools.jar"; do
        if [ -f "$candidate" ]; then
            echo "jar:$candidate"
            return 0
        fi
    done
    return 1
}

if ! runner="$(find_tlc)"; then
    echo "TLC not found. Install tla2tools.jar (or set TLA2TOOLS_JAR) to model-check specs/tla/." >&2
    exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for spec in "$specs_dir"/*.tla; do
    base="$(basename "$spec" .tla)"
    cfg="$specs_dir/$base.cfg"
    echo "Checking $base..."
    case "$runner" in
        bin:*)
            "${runner#bin:}" -deadlock -metadir "$tmp/$base" -config "$cfg" "$spec"
            ;;
        jar:*)
            java -XX:+UseParallelGC -cp "${runner#jar:}" tlc2.TLC \
                -deadlock -metadir "$tmp/$base" -config "$cfg" "$spec"
            ;;
    esac
done
echo "All TLA+ specs passed."
