#!/bin/bash
# Finds names that nothing defines: a forgotten require only shows up in the game when somebody reaches that line.
# tests/offline/names.sh <path to luau-analyze>
cd "$(dirname "$0")/../.."
known="CFrame|UDim2|UDim|Enum|task|workspace|script|game|Vector3|Vector2|Instance|Color3|NumberRange|NumberSequence|NumberSequenceKeypoint|ColorSequence|ColorSequenceKeypoint|warn|Random|RaycastParams|OverlapParams|TweenInfo|PhysicalProperties|Content|Font|Region3|BrickColor|Rect|DateTime|plugin|settings|_G"
bad=$(find src tests tools -name "*.luau" -not -path "*/offline/*" | while read f; do "$1" "$f" 2>&1 | grep "Unknown global" | grep -vE "Unknown global '($known)'"; done)
[ -z "$bad" ] && echo "every name is defined" || { echo "$bad"; exit 1; }
