#!/bin/sh
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
overlay=$(mktemp)
trap 'rm -f "$overlay"' EXIT
printf '{"Replace":{"%s/vv/dispatches/p0_baseline_test.go":"%s/baseline_test.go.txt"}}\n' "$PWD" "$dir" > "$overlay"
go test -count=1 -overlay="$overlay" ./vv/dispatches -run '^TestP0Baseline' -v
