#!/bin/sh
set -eu

# Xcode compiles this generated source into the app before signing it.
revision=""
if [ "$CONFIGURATION" = Debug ] && [ -e "$SRCROOT/.git" ]; then
    cd "$SRCROOT"
    if revision=$(git rev-parse --short HEAD 2>/dev/null) &&
       changes=$(GIT_OPTIONAL_LOCKS=0 git status --porcelain --untracked-files=normal 2>/dev/null); then
        if [ -n "$changes" ]; then
            revision="$revision (local edits)"
        fi
    else
        revision=""
    fi
fi

source="enum BuildRevision { static let value = \"$revision\" }"
if [ ! -f "$SCRIPT_OUTPUT_FILE_0" ] || [ "$(cat "$SCRIPT_OUTPUT_FILE_0")" != "$source" ]; then
    printf '%s\n' "$source" > "$SCRIPT_OUTPUT_FILE_0"
fi
