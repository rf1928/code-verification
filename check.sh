#!/bin/bash
# Run the appropriate static-analysis tool for each file given.
# Every invocation works without a local install (npx downloads and caches).
#
# Usage: check.sh <file> [file...]
# Exit:  0 = all clean, 1 = findings, 2 = usage error

set -uo pipefail

if [ $# -eq 0 ]; then
    echo "usage: $(basename "$0") <file> [file...]" >&2
    exit 2
fi

rc=0

run() {
    # run <label> <command...>
    local label="$1"; shift
    echo "--- $label"
    if "$@"; then
        return 0
    else
        rc=1
        return 1
    fi
}

for f in "$@"; do
    if [ ! -f "$f" ]; then
        echo "SKIP  $f (not a file)" >&2
        rc=1
        continue
    fi

    echo
    echo "=== $f"

    case "$f" in
        *.py)
            run "pyright" npx --yes pyright "$f"
            if command -v uvx >/dev/null 2>&1; then
                run "ruff" uvx ruff check "$f"
            elif command -v ruff >/dev/null 2>&1; then
                run "ruff" ruff check "$f"
            else
                echo "--- ruff: not available (install uv or ruff for lint checks)"
            fi
            ;;

        *.sh|*.bash|*.command)
            run "bash -n" bash -n "$f"
            run "shellcheck" npx --yes shellcheck "$f"
            ;;

        *.cpp|*.cc|*.cxx|*.hpp|*.hh|*.h)
            # -x c++ so headers are parsed as C++ rather than C
            run "clang syntax" clang -fsyntax-only -Wall -Wextra -x c++ "$f"
            run "clang analyze" clang --analyze -x c++ "$f" -o /dev/null
            if [ ! -f "compile_commands.json" ]; then
                echo "--- note: no compile_commands.json in \$PWD; include errors may be spurious."
                echo "    generate with: cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
            fi
            ;;

        *.c)
            run "clang syntax" clang -fsyntax-only -Wall -Wextra "$f"
            run "clang analyze" clang --analyze "$f" -o /dev/null
            ;;

        *.json)
            run "json syntax" python3 -m json.tool "$f" --json-lines /dev/null 2>/dev/null \
                || run "json syntax" python3 -c "import json,sys;json.load(open(sys.argv[1]));print('valid JSON')" "$f"
            ;;

        *)
            echo "--- no checker registered for this extension"
            ;;
    esac
done

echo
if [ $rc -eq 0 ]; then
    echo "== all clean"
else
    echo "== findings above (exit $rc)"
fi
exit $rc
