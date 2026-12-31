#!/bin/bash
# PostToolUse hook: rebuild ProfitKing after Claude edits a Swift file.
# On a compile failure it exits 2, which sends the compiler errors back to Claude.
set -uo pipefail

file=$(jq -r '.tool_input.file_path // .tool_response.filePath // empty')
project_dir="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"

# Only Swift files inside this project trigger a build.
[[ "$file" == *.swift && "$file" == "$project_dir"/* ]] || exit 0

cd "$project_dir" || exit 0

# Shares DerivedData with `make`, so builds stay incremental.
# build-for-testing also compiles ProfitKingTests, catching breakage there too.
log=$(xcodebuild -project ProfitKing.xcodeproj -scheme ProfitKing \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build/DerivedData CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
  -quiet build-for-testing 2>&1)
status=$?

if [[ $status -ne 0 ]]; then
  errors=$(grep -E ': error: ' <<<"$log" | sed "s|$project_dir/||" | sort -u | head -30)
  {
    echo "ProfitKing build FAILED after editing ${file#"$project_dir"/}:"
    if [[ -n "$errors" ]]; then echo "$errors"; else tail -30 <<<"$log"; fi
  } >&2
  exit 2
fi
exit 0
