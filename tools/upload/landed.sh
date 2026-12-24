#!/bin/bash
# After Studio took the upload: this is what it holds now
WORK=${WORK:-/home/claude/work}
rm -rf "$WORK/base_v28"; cp -r "$WORK/base_next" "$WORK/base_v28"
