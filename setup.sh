#!/bin/bash
# Thin wrapper — delegates to the unified sync script in setup mode.
#
# Backwards compatibility: a leading non-flag arg is treated as a branch name and
# translated to `--branch <name>` before being forwarded.

SCRIPT="$(dirname "$0")/hooks/sync-graphql-migration.sh"

BACKCOMPAT_ARGS=()
if [[ $# -ge 1 && "$1" != -* ]]; then
  BACKCOMPAT_ARGS+=(--branch "$1")
  shift
fi

exec "$SCRIPT" --setup "${BACKCOMPAT_ARGS[@]}" "$@"