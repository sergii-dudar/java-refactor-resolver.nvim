#!/bin/sh
# Runs one refactor scenario headlessly and prints the resulting tree, package/import lines and javac status.
#
#   run.sh <fixture-dir> <src> <dst> [<src> <dst> ...]
#
# The moves themselves are performed by driver.lua (like a file manager would), then the module fixes the
# project in test mode. Requires: nvim, rg, fd, gsed (macOS) / sed, javac.
set -u
P="$1"
shift
S=$(cd "$(dirname "$0")" && pwd)
# tests/regression -> plugin root
PLUGIN=$(cd "$S/../.." && pwd)
# reef.nvim: $REEF_PATH, else ~/tools/nvim.projects/reef.nvim, else the lazy.nvim folder
REEF=${REEF_PATH:-}
if [ -z "$REEF" ]; then
    for d in "$HOME/tools/nvim.projects/reef.nvim" "$HOME/.local/share/nvim/lazy/reef.nvim"; do
        if [ -f "$d/lua/reef/log.lua" ]; then
            REEF=$d
            break
        fi
    done
fi
if [ -z "$REEF" ]; then
    echo "reef.nvim not found: set REEF_PATH" >&2
    exit 1
fi

# stdin from /dev/null: the rg searches of the plugin get no path, and rg reads stdin when it is a pipe
# (a headless run from a script would hang)
(cd "$P" && nvim --headless -u NONE --cmd "set rtp+=$PLUGIN" --cmd "set rtp+=$REEF" -l "$S/driver.lua" "$@" </dev/null 2>&1)

echo "=== TREE ==="
(cd "$P" && find src -name '*.java' | sort)
echo "=== PACKAGE / IMPORT LINES ==="
(cd "$P" && grep -rn --include='*.java' -E '^(package|import) ' src | sort)

rm -rf "$P/out" && mkdir -p "$P/out"
echo "=== JAVAC MAIN ==="
find "$P/src/main" -name '*.java' >"$P/out/main.txt"
javac -d "$P/out" "@$P/out/main.txt" && echo "main OK"
echo "=== JAVAC TEST ==="
find "$P/src/test" -name '*.java' >"$P/out/test.txt"
javac -d "$P/out" -cp "$P/out" "@$P/out/test.txt" && echo "test OK"
