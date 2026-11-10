#!/bin/bash
# Runs every std cell sim in this directory and prints a PASS/FAIL summary.
# Usage: bash scripts/block_level/std_cells/sim_all.sh

# Derive REPO_ROOT from this script's location so it works from any shell (zsh included).
export REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
mkdir -p "$REPO_ROOT/output"

cd "$REPO_ROOT/scripts/block_level/std_cells" || exit 1

fail=0
for script in sim_*.sh; do
    [ "$script" = "sim_all.sh" ] && continue
    cell="${script#sim_}"
    cell="${cell%.sh}"
    log=$(bash "$script" 2>&1)
    if [ $? -ne 0 ] || echo "$log" | grep -qiE "error|fatal"; then
        echo "FAIL  $cell"
        echo "$log" | head -5 | sed 's/^/      /'
        fail=1
    else
        echo "PASS  $cell"
    fi
done

exit $fail
