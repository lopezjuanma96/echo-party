#!/bin/bash
# Runs the headless test suites and reports runtime script errors, which Godot
# itself exits 0 on. Usage: tests/run_suites.sh [shard] [shards] [parallel]
# With shards, start each one side by side: `run_suites.sh 0 3`, `1 3`, `2 3`.
# Every suite gets its own empty user directory, so no real save is touched.
# The clock is fixed, so a busy machine cannot change what happens between two checks.
cd "$(dirname "$0")/.." || exit 2
shard=${1:-0}; shards=${2:-1}; parallel=${3:-3}
one() {
	data=$(mktemp -d); start=$SECONDS
	out=$(XDG_DATA_HOME=$data timeout 110 godot --headless --fixed-fps 60 --path . -s "$1" 2>&1); code=$?
	rm -rf "$data"
	if [ $code -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error|FAILED' <<<"$out"; then
		echo "FAIL $1 (exit $code, $((SECONDS - start))s)"
		grep -E '^ERROR|SCRIPT ERROR|Parse Error|FAILED|res://' <<<"$out" | head -15
		return 1
	fi
	echo "ok   $1 ($((SECONDS - start))s)"
}
export -f one
ls -S tests/test_*.gd | awk -v s="$shard" -v n="$shards" 'NR % n == s' | xargs -P "$parallel" -I{} bash -c 'one {}'
