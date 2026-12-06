#!/bin/bash
# ~/.git-scripts/git-update.sh
# Check for a newer git-flow release and update from the managed clone (~/.git-flow)
#
#   git update-flow [--check] [--yes] [--json]
#   git-update.sh --notify     (internal: one-line stderr notice from a cached check)

set -euo pipefail

# ─── Helpers ────────────────────────────────────────────────────
JSON=false

SCRIPTS_DIR="$HOME/.git-scripts"
SRC="$HOME/.git-flow"
REPO_URL="${GITFLOW_REPO:-https://github.com/iamantoniodinuzzo/git-flow.git}"
CACHE="$SCRIPTS_DIR/.update-cache"      # "<epoch> <latest tag>"
VERSION_FILE="$SCRIPTS_DIR/VERSION"     # a semver tag, or "dev"
CHECK_TTL=86400                         # background refresh at most once a day

export GIT_TERMINAL_PROMPT=0

json_escape() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

emit_error() {
  if [ "$JSON" = true ]; then
    printf '{"status":"error","code":"%s","message":"%s"}\n' \
      "$1" "$(json_escape "$2")"
  else
    printf '❌ %s\n' "$2"
  fi
  exit 1
}

is_semver() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; }

# is_newer <candidate> <current>: true when candidate sorts strictly above current
is_newer() {
  [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$1" ]
}

installed_version() {
  if [ -f "$VERSION_FILE" ]; then tr -d '[:space:]' < "$VERSION_FILE"; else printf 'unknown'; fi
}

# Highest release tag on the remote (empty when none); non-zero when unreachable.
latest_tag() {
  local refs
  refs=$(git ls-remote --tags --refs "$REPO_URL" 2>/dev/null) || return 1
  printf '%s\n' "$refs" | sed 's|.*refs/tags/||' \
    | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1 || true
}

read_cache() {
  CACHE_TS=0; CACHE_TAG=""
  if [ -f "$CACHE" ]; then read -r CACHE_TS CACHE_TAG < "$CACHE" || true; fi
  [[ "$CACHE_TS" =~ ^[0-9]+$ ]] || CACHE_TS=0
}

write_cache() { printf '%s %s\n' "$(date +%s)" "$1" > "$CACHE" 2>/dev/null || true; }

# ─── --notify: cheap, silent, never fails ────────────────────────
notify() {
  [ -z "${CI:-}" ] || return 0
  [ "$(git config --bool gitflow.updatecheck 2>/dev/null || true)" != "false" ] || return 0

  local cur; cur=$(installed_version)
  is_semver "$cur" || return 0    # dev / unknown installs never get notices

  read_cache
  if [ -n "$CACHE_TAG" ] && is_newer "$CACHE_TAG" "$cur"; then
    printf 'ℹ️  git-flow %s available (installed %s) — run: git update-flow\n' "$CACHE_TAG" "$cur" >&2
  fi

  if [ $(( $(date +%s) - CACHE_TS )) -ge "$CHECK_TTL" ]; then
    # Refresh detached so the command never waits on the network. On failure keep the
    # old tag but still bump the timestamp, so an offline machine retries once a day.
    (
      prev="$CACHE_TAG"
      if tag=$(latest_tag) && [ -n "$tag" ]; then write_cache "$tag"; else write_cache "$prev"; fi
    ) </dev/null >/dev/null 2>&1 &
  fi
}

# ─── update ──────────────────────────────────────────────────────
main() {
  local check_only=false assume_yes=false arg
  for arg in "$@"; do
    case "$arg" in
      --notify) notify; return 0 ;;
      --check)  check_only=true ;;
      --yes|-y) assume_yes=true ;;
      --json)   JSON=true; assume_yes=true ;;
      *) emit_error "unknown_flag" "Unknown flag: $arg. Usage: git update-flow [--check] [--yes] [--json]" ;;
    esac
  done

  local cur latest
  cur=$(installed_version)
  if ! is_semver "$cur"; then
    emit_error "not_managed" "Installed version is '$cur' (not a managed release install), so updates are disabled. Run 'bash install.sh' from a git-flow clone to switch to release installs."
  fi

  latest=$(latest_tag) || emit_error "network_failed" "Could not reach $REPO_URL to look for releases."
  [ -n "$latest" ] || emit_error "no_releases" "No release tags found at $REPO_URL."
  write_cache "$latest"

  if ! is_newer "$latest" "$cur"; then
    if [ "$JSON" = true ]; then
      printf '{"status":"ok","installed":"%s","latest":"%s","update_available":false}\n' "$cur" "$latest"
    else
      printf '✅ git-flow %s is up to date\n' "$cur"
    fi
    return 0
  fi

  if [ "$check_only" = true ]; then
    if [ "$JSON" = true ]; then
      printf '{"status":"ok","installed":"%s","latest":"%s","update_available":true}\n' "$cur" "$latest"
    else
      printf 'git-flow %s available (installed %s) — run: git update-flow\n' "$latest" "$cur"
    fi
    return 0
  fi

  # Fetch exactly the release tag into the managed clone
  if [ ! -d "$SRC/.git" ]; then
    git clone --quiet --depth 1 --branch "$latest" "$REPO_URL" "$SRC" >/dev/null 2>&1 \
      || emit_error "fetch_failed" "Could not clone $REPO_URL into $SRC."
  else
    git -C "$SRC" fetch --quiet --depth 1 "$REPO_URL" "+refs/tags/$latest:refs/tags/$latest" >/dev/null 2>&1 \
      || emit_error "fetch_failed" "Could not fetch tag $latest into $SRC."
  fi

  if [ "$JSON" = false ]; then
    printf 'git-flow %s → %s\n\n' "$cur" "$latest"
    git -C "$SRC" show "$latest:CHANGELOG.md" 2>/dev/null \
      | awk -v new="$latest" -v old="$cur" '
          /^## \[/ { v=$0; sub(/^## \[/, "", v); sub(/\].*/, "", v); if (v == old) exit; if (v == new) p = 1 }
          p' | head -n 60 || true
    printf '\n'
  fi

  if [ "$assume_yes" = false ]; then
    printf 'Install %s? [Y/n] ' "$latest"
    local answer=""
    read -r answer || { printf '\n'; emit_error "no_tty" "No answer available. Re-run with --yes to update non-interactively."; }
    case "$answer" in
      ""|y|Y|yes|YES) ;;
      *) printf 'Cancelled.\n'; return 0 ;;
    esac
  fi

  git -C "$SRC" checkout --quiet --force "$latest" >/dev/null 2>&1 \
    || emit_error "fetch_failed" "Could not check out tag $latest in $SRC."

  if [ "$JSON" = true ]; then
    bash "$SRC/install.sh" >/dev/null 2>&1 \
      || emit_error "install_failed" "install.sh from $latest failed. Run 'bash $SRC/install.sh' to see why."
    printf '{"status":"ok","previous":"%s","installed":"%s","updated":true}\n' "$cur" "$latest"
  else
    # Hand off: the installer replaces this very script, so never return into it
    exec bash "$SRC/install.sh"
  fi
}

# Single line on purpose: bash must not read further from this file once main
# starts, because install.sh overwrites it.
main "$@"; exit $?
