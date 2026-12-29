#!/bin/bash
# Plays a balance matrix in several processes at once and prints each part in turn.
# Rows are seeded and independent, so the result is the same as one long run.
# Usage: tests/run_sharded.sh <run_matrix|court_matrix> [shards] [matrix args...]
cd "$(dirname "$0")/.." || exit 2
script=$1; shards=${2:-5}; shift 2
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
pids=()
for ((i = 0; i < shards; i++)); do
	XDG_DATA_HOME="$out/data$i" timeout 300 godot --headless --fixed-fps 60 --path . \
		-s "tests/$script.gd" -- "--shard=$i/$shards" "$@" >"$out/$i.txt" 2>&1 &
	pids+=($!)
done
failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
cat "$out"/*.txt | grep -v '^Godot Engine\|^$' | awk '!seen[$0]++'
exit $failed
