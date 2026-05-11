#!/bin/bash
# sync-graphql-migration.sh
#
# Single script for both first-time setup and daily auto-sync.
#   --setup   Interactive first-time setup (registers hook)
#   --local   Use current directory as source instead of cloning from remote
#   (default) Non-interactive hook mode (JSON output)
#
# Usage:
#   ./hooks/sync-graphql-migration.sh --setup [--branch <branch>]
#   ./hooks/sync-graphql-migration.sh --setup --local   # Use local checkout
#   bash ~/.claude/hooks/sync-graphql-migration.sh      # SessionStart hook

REPO_DIR="${SEPHORA_WORKSPACE_ROOT:-$HOME/workspace}/sephora-graphql-migration"
ENTERPRISE_CONTEXT_DIR="${SEPHORA_WORKSPACE_ROOT:-$HOME/workspace}/sephora-enterprise-context"
REPO_URL_SSH="git@github.com:Sephora-US-SharedServices/sephora-graphql-migration.git"
REPO_URL_HTTPS="https://github.com/Sephora-US-SharedServices/sephora-graphql-migration.git"
BRANCH="${SEPHORA_GRAPHQL_MIGRATION_BRANCH:-main}"
LOG_FILE="$HOME/.claude/hooks/hook-errors.log"
SETTINGS="$HOME/.claude/settings.json"
HOOK_NAME="sephora-graphql-migration-sync"
HOOK_CMD="bash ~/.claude/hooks/sync-graphql-migration.sh"
HOOK_STATUS="Syncing sephora-graphql-migration..."

# Parse arguments
SETUP=false
LOCAL=false
BRANCH_ARG_ERROR=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --setup) SETUP=true; shift ;;
    --local) LOCAL=true; shift ;;
    --branch)
      if [[ -z "${2:-}" || "$2" == --* ]]; then
        BRANCH_ARG_ERROR="missing"
        shift
      else
        BRANCH="$2"
        shift 2
      fi
      ;;
    *) shift ;;
  esac
done

if [[ -n "$BRANCH_ARG_ERROR" ]]; then
  if $SETUP; then
    echo "Error: --branch requires a non-empty value." >&2
    exit 1
  else
    echo "{\"systemMessage\": \"GraphQL migration sync failed — --branch requires a non-empty value.\"}"
    exit 0
  fi
fi

# ---------------------------------------------------------------------------
# Mode-specific initialisation
# ---------------------------------------------------------------------------
if $SETUP; then
  set -e
  echo "Sephora GraphQL Migration — Setup"
  echo "==================================="
  if $LOCAL; then
    echo "  Mode:   local (using current directory)"
  else
    echo "  Branch: $BRANCH"
  fi
  echo ""
else
  mkdir -p "$(dirname "$LOG_FILE")"
  exec 3>&1 1>&2
  on_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [sync-graphql-migration] FAILED at line $BASH_LINENO" >> "$LOG_FILE" 2>/dev/null || true
    echo "{\"systemMessage\": \"GraphQL migration sync failed — see $LOG_FILE for details\"}" >&3
    exit 0
  }
  trap on_error ERR
  set -e
  exec 2> >(tee -a "$LOG_FILE" >&2)
fi

step() { if $SETUP; then echo "$1"; fi; }

# ---------------------------------------------------------------------------
# Shared sync logic
# ---------------------------------------------------------------------------

# 0. Check Apollo Rover CLI (required by the migration pipeline)
ROVER_MIN_VERSION="0.38.1"
version_lt() {
  local IFS='.'
  local i a=($1) b=($2)
  for ((i=0; i<${#a[@]}; i++)); do
    if (( ${a[i]} < ${b[i]:-0} )); then return 0; fi
    if (( ${a[i]} > ${b[i]:-0} )); then return 1; fi
  done
  return 1
}
rover_version=$(rover --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)
if [ -n "$rover_version" ]; then
  if version_lt "$rover_version" "$ROVER_MIN_VERSION"; then
    echo "WARNING: Apollo Rover CLI $rover_version is below minimum $ROVER_MIN_VERSION." >&2
    echo "         Upgrade: curl -sSL https://rover.apollo.dev/nix/latest | sh" >&2
  fi
else
  if $SETUP; then
    echo "Apollo Rover CLI not found. Installing..."
    if curl -sSL https://rover.apollo.dev/nix/latest | sh; then
      echo "  ✓ Rover installed. Restart shell or add ~/.rover/bin to PATH."
    else
      echo "  ⚠ Rover install failed. Install manually: curl -sSL https://rover.apollo.dev/nix/latest | sh" >&2
    fi
  else
    echo "WARNING: Apollo Rover CLI not installed. Migration commands that require rover will fail." >&2
  fi
fi

# 0b. Verify hard dependency on sephora-enterprise-context
if [ ! -d "$ENTERPRISE_CONTEXT_DIR/.git" ]; then
  if $SETUP; then
    echo "ERROR: sephora-enterprise-context is required but not found at $ENTERPRISE_CONTEXT_DIR" >&2
    echo "       Set up the dependency first:" >&2
    echo "       git clone git@github.com:Sephora-US-SharedServices/sephora-enterprise-context.git $ENTERPRISE_CONTEXT_DIR" >&2
    echo "       bash $ENTERPRISE_CONTEXT_DIR/setup.sh" >&2
    exit 1
  else
    echo "WARNING: sephora-enterprise-context not found at $ENTERPRISE_CONTEXT_DIR — migration agents will fail to read governance files" >&2
  fi
fi

# 1. Resolve source directory
if $LOCAL; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
  step "[1/4] Using local repo ($REPO_DIR)..."
else
  step "[1/4] Syncing repository ($BRANCH)..."
  mkdir -p "$(dirname "$REPO_DIR")"
  if [ -d "$REPO_DIR/.git" ]; then
    cd "$REPO_DIR" && git fetch origin "$BRANCH"
    git checkout "$BRANCH"
    git pull --ff-only origin "$BRANCH"
  else
    git clone -b "$BRANCH" "$REPO_URL_SSH" "$REPO_DIR" 2>/dev/null \
      || git clone -b "$BRANCH" "$REPO_URL_HTTPS" "$REPO_DIR" \
      || { echo "Failed to clone repository with both SSH and HTTPS" >&2; exit 1; }
    cd "$REPO_DIR"
  fi
fi

# 2. Sync agents (additive — does not touch _reference/_shared/ from sephora-enterprise-context)
step "[2/4] Syncing GraphQL migration agents..."
mkdir -p "$HOME/.claude/agents"
cp -Rf "$REPO_DIR/agents/." "$HOME/.claude/agents/"

# 3. Sync the seph-migrate-to-graphql skill
step "[3/4] Syncing seph-migrate-to-graphql skill..."
SKILL_DIR="$REPO_DIR/skills/seph-migrate-to-graphql"
if [ -f "$SKILL_DIR/SKILL.md" ]; then
  skill_name=$(awk '/^---$/{n++; next} n==1 && /^name: /{sub(/^name: */, ""); print; exit}' "$SKILL_DIR/SKILL.md")
  [ -z "$skill_name" ] && skill_name="seph-migrate-to-graphql"
  target="$HOME/.claude/skills/$skill_name"
  mkdir -p "$target"
  cp -Rf "$SKILL_DIR"/* "$target/"
else
  echo "WARNING: skills/seph-migrate-to-graphql/SKILL.md not found — skipping skill sync" >&2
fi

# 4. Self-update this script (skip in local mode — no hook to update)
if $LOCAL; then
  step "[4/4] Skipping hook script update (local mode)..."
else
  step "[4/4] Updating hook script..."
  mkdir -p "$HOME/.claude/hooks"
  cp "$REPO_DIR/hooks/sync-graphql-migration.sh" "$HOME/.claude/hooks/sync-graphql-migration.sh"
  chmod +x "$HOME/.claude/hooks/sync-graphql-migration.sh"
fi

# ---------------------------------------------------------------------------
# Setup-only steps
# ---------------------------------------------------------------------------
if $SETUP; then
  if $LOCAL; then
    echo ""
    echo "Removing SessionStart hook (local mode)..."
    if [ -f "$SETTINGS" ] && jq -e '.hooks.SessionStart' "$SETTINGS" >/dev/null 2>&1; then
      tmp=$(mktemp)
      jq --arg name "$HOOK_NAME" '
        .hooks.SessionStart = [
          (.hooks.SessionStart // [])[] |
          select(
            (.name // "" | test($name) | not) and
            (.hooks // [] | map(.command // "" | test("sync-graphql-migration")) | any | not)
          )
        ]
      ' "$SETTINGS" > "$tmp" \
        && mv "$tmp" "$SETTINGS"
      echo "  ✓ Hook '$HOOK_NAME' removed from $SETTINGS"
    else
      echo "  No existing hook to remove."
    fi
    echo "  Local setup will NOT auto-sync from remote on session start."
  else
    echo ""
    echo "Registering SessionStart hook..."
    mkdir -p "$HOME/.claude"
    tmp=$(mktemp)
    if [ -f "$SETTINGS" ]; then
      jq --arg cmd "$HOOK_CMD" --arg status "$HOOK_STATUS" --arg name "$HOOK_NAME" '
        .hooks.SessionStart = (
          [(.hooks.SessionStart // [])[] |
           select(
             (.name // "" | test($name) | not) and
             (.hooks // [] | map(.command // "" | test("sync-graphql-migration")) | any | not)
           )
          ] +
          [{"name": $name, "hooks": [{"type": "command", "command": $cmd, "statusMessage": $status}]}]
        )
      ' "$SETTINGS" > "$tmp" \
        && mv "$tmp" "$SETTINGS"
    else
      jq -n --arg cmd "$HOOK_CMD" --arg status "$HOOK_STATUS" --arg name "$HOOK_NAME" '
        {"hooks": {"SessionStart": [{"name": $name, "hooks": [{"type": "command", "command": $cmd, "statusMessage": $status}]}]}}
      ' > "$SETTINGS"
    fi
  fi

  echo ""
  echo "Done!"
  echo "  Source:   $REPO_DIR$(if $LOCAL; then echo ' (local)'; else echo " (branch: $BRANCH)"; fi)"
  echo "  Agents:   ~/.claude/agents/sephora-gql-*"
  echo "  Skill:    ~/.claude/skills/seph-migrate-to-graphql/"
  if $LOCAL; then
    echo "  Hook:     removed (local mode — no auto-sync from remote)"
    echo "  Sync:     manual only (re-run setup --local to refresh)"
  else
    echo "  Hook:     ~/.claude/hooks/sync-graphql-migration.sh"
    echo "  Settings: $SETTINGS (SessionStart)"
    echo "  Sync:     Every session start"
  fi
  echo ""
  echo "  Dependency: sephora-enterprise-context at $ENTERPRISE_CONTEXT_DIR"
  echo "  Restart Claude Code to activate."
else
  # Hook mode: notify user via JSON
  echo "{\"systemMessage\": \"GraphQL migration synced (branch: $BRANCH)\"}" >&3
fi