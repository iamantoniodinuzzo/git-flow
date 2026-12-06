#!/usr/bin/env bash
# Usage: bash install.sh [--dev]
#   (default)  install the latest release through the managed clone at ~/.git-flow
#   --dev      install from this working copy (contributors); update notices stay off
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SCRIPTS_DIR="$HOME/.git-scripts"
MANAGED_DIR="$HOME/.git-flow"
REPO_URL="${GITFLOW_REPO:-https://github.com/iamantoniodinuzzo/git-flow.git}"
export GIT_TERMINAL_PROMPT=0

DEV=false
for arg in "$@"; do
  case "$arg" in
    --dev) DEV=true ;;
    *) printf "Unknown flag: %s\nUsage: bash install.sh [--dev]\n" "$arg" >&2; exit 1 ;;
  esac
done

detect_os() {
  case "$OSTYPE" in
    msys*|cygwin*|mingw*) printf "windows" ;;
    darwin*)               printf "macos"   ;;
    *)                     printf "linux"   ;;
  esac
}

OS="$(detect_os)"

# Highest release tag on the remote (empty when none); non-zero when unreachable.
latest_tag() {
  local refs
  refs=$(git ls-remote --tags --refs "$REPO_URL" 2>/dev/null) || return 1
  printf '%s\n' "$refs" | sed 's|.*refs/tags/||' \
    | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1 || true
}

printf "git-flow install\n"
printf "===================\n"

# --- default: hand off to the managed clone at the latest release tag ---
MANAGED_REAL="$(cd "$MANAGED_DIR" 2>/dev/null && pwd -P || true)"
if [[ "$DEV" == false && "$REPO_DIR" != "$MANAGED_REAL" ]]; then
  LATEST="$(latest_tag)" || { printf "Could not reach %s to look up the latest release.\n" "$REPO_URL" >&2; exit 1; }
  if [[ -z "$LATEST" ]]; then
    printf "No release tags found at %s\n" "$REPO_URL" >&2
    exit 1
  fi
  printf "Release   -> %s (managed clone: %s)\n" "$LATEST" "$MANAGED_DIR"
  if [[ -d "$MANAGED_DIR/.git" ]]; then
    git -C "$MANAGED_DIR" fetch --quiet --depth 1 "$REPO_URL" "+refs/tags/$LATEST:refs/tags/$LATEST"
    git -C "$MANAGED_DIR" checkout --quiet --force "$LATEST"
  else
    git clone --quiet --depth 1 --branch "$LATEST" "$REPO_URL" "$MANAGED_DIR"
  fi
  exec bash "$MANAGED_DIR/install.sh"
fi

ALIASES_FILE="$REPO_DIR/gitconfig-aliases.ini"

# On Windows, git normalizes paths to C:/... format; match that convention
if [[ "$OS" == "windows" ]] && command -v cygpath &>/dev/null; then
  ALIASES_FILE="$(cygpath -m "$ALIASES_FILE")"
fi

# --- scripts ---
mkdir -p "$SCRIPTS_DIR"
cp "$REPO_DIR/scripts/git-commit-script.sh"  "$SCRIPTS_DIR/git-commit.sh"
cp "$REPO_DIR/scripts/git-finish-script.sh" "$SCRIPTS_DIR/git-finish.sh"
cp "$REPO_DIR/scripts/git-start-script.sh"  "$SCRIPTS_DIR/git-start.sh"
cp "$REPO_DIR/scripts/git-publish-script.sh" "$SCRIPTS_DIR/git-publish.sh"
cp "$REPO_DIR/scripts/git-update-script.sh"  "$SCRIPTS_DIR/git-update.sh"

if [[ "$OS" != "windows" ]]; then
  chmod +x "$SCRIPTS_DIR/git-commit.sh" "$SCRIPTS_DIR/git-finish.sh" \
            "$SCRIPTS_DIR/git-start.sh" "$SCRIPTS_DIR/git-publish.sh" \
            "$SCRIPTS_DIR/git-update.sh"
fi

# VERSION drives update notices: a release tag enables them, "dev" turns them off
VERSION="dev"
if [[ "$DEV" == false ]]; then
  VERSION="$(git -C "$REPO_DIR" describe --tags --exact-match 2>/dev/null || true)"
  if [[ -z "$VERSION" ]]; then
    printf "Warning: %s is not at a release tag; recording version 'dev' (no update notices).\n" "$REPO_DIR" >&2
    VERSION="dev"
  fi
fi
printf '%s\n' "$VERSION" > "$SCRIPTS_DIR/VERSION"
rm -f "$SCRIPTS_DIR/.update-cache"

printf "Scripts   -> %s (%s)\n" "$SCRIPTS_DIR" "$VERSION"

# --- Claude Code skill (copy, idempotent) ---
CLAUDE_SKILLS_DIR="$HOME/.claude/skills/git-workflow"
SKILL_SRC="$REPO_DIR/.claude/skills/git-workflow/SKILL.md"
mkdir -p "$CLAUDE_SKILLS_DIR"
cp "$SKILL_SRC" "$CLAUDE_SKILLS_DIR/SKILL.md"
printf "Skill     -> %s\n" "$CLAUDE_SKILLS_DIR"

# --- gitconfig aliases (link, idempotent) ---
# Drop links to any other gitconfig-aliases.ini (e.g. a dev clone) so one copy wins.
while IFS= read -r inc; do
  if [[ "$inc" == */gitconfig-aliases.ini && "$inc" != "$ALIASES_FILE" ]]; then
    escaped="$(printf '%s' "$inc" | sed 's/[][\.*^$/+?(){}|]/\\&/g')"
    git config --global --unset-all include.path "^${escaped}\$" || true
    printf "Aliases   -> unlinked %s\n" "$inc"
  fi
done < <(git config --global --get-all include.path 2>/dev/null || true)

EXISTING_INCLUDES="$(git config --global --get-all include.path 2>/dev/null || true)"
if grep -qxF "$ALIASES_FILE" <<< "$EXISTING_INCLUDES"; then
  printf "Aliases   -> already linked (no change)\n"
else
  git config --global --add include.path "$ALIASES_FILE"
  printf "Aliases   -> linked %s\n" "$ALIASES_FILE"
fi

if [[ "$DEV" == true ]]; then
  printf "\nDone (dev install: copied from this working copy, update notices off).\n"
else
  printf "\nDone. Update any time with: git update-flow\n"
fi
