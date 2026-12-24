#!/bin/bash
# Studio holds exactly the last commit: use this after a pause, or on a new machine
cd "$(dirname "$0")/../.." || exit 1
WORK=${WORK:-/home/claude/work}
rm -rf "$WORK/base_v28"; mkdir -p "$WORK/base_v28"; git archive HEAD src tools | tar -x -C "$WORK/base_v28"
