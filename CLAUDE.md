# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Project Is

**git-flow** is a GitFlow automation toolkit for Git that provides Conventional Commits automation and interactive commit workflows. It is distributed as Bash scripts and Git alias configuration — not a compiled application.

## Commands

**Lint (shell scripts):**
```bash
shellcheck scripts/*.sh
```

**Install locally for testing:**
```bash
bash install.sh --dev   # copies THIS working copy to ~/.git-scripts/, VERSION=dev, update notices off
```
Plain `bash install.sh` installs the latest *release tag* through the managed clone at `~/.git-flow` instead (it won't see unreleased work).

On Windows, scripts must run under Git Bash (not PowerShell). The aliases call `bash ~/.git-scripts/git-commit.sh`, so Git for Windows must be installed.

**Manual testing checklist (from CONTRIBUTING.md):**
```bash
git init-flow                 # creates develop from main/master, pushes to origin
git start feature 123_test    # branch creation
git c                          # interactive commit
git finish                     # merge + close
git start hotfix 1.2.1_fix
git finish
```

## Architecture

### Core Files

- `scripts/git-commit-script.sh` — invoked by `git c` alias; opens the user's editor with a Conventional Commits template, validates the message, injects issue references, and commits; supports `-m`/`--body`/`--json` for non-interactive use
- `scripts/git-finish-script.sh` — invoked by `git finish`; auto-generates a merge message from branch metadata and commit history, then merges, tags, and cleans up; supports `--yes`/`--json`/`--keep-worktree` (from a linked worktree it merges where each target is checked out and removes the worktree)
- `scripts/git-start-script.sh` — invoked by `git start`; creates a typed branch from the correct base; supports `--json` and `--worktree [<path>]` (new linked worktree, main checkout untouched)
- `scripts/git-publish-script.sh` — invoked by `git publish`; pushes current branch to origin; supports `--json`
- `gitconfig-aliases.ini` — Git aliases installed to `~/.gitconfig`; defines `git start`, `git finish`, `git c`, `git publish`, `git sync`, `git st-flow`, `git init-flow`, `git update-flow`
- `.claude/skills/git-workflow/SKILL.md` — Claude Code skill; AI-facing contract for all aliases. `install.sh` copies it to `~/.claude/skills/git-workflow/SKILL.md` so it is active globally in any repo using these aliases
- `scripts/git-update-script.sh` — invoked by `git update-flow` (and `--notify` from the other four scripts); looks up the latest release tag with `git ls-remote`, caches it in `~/.git-scripts/.update-cache` (refreshed in the background at most once per 24h), prints a one-line stderr notice when newer, and on `update-flow` fetches the tag into `~/.git-flow`, shows the CHANGELOG delta and re-runs that clone's `install.sh`. Silent for `dev` installs, `--json`, `CI`, and `gitflow.updatecheck=false`
- Installation: run `bash install.sh` (or `.\install.bat` on Windows). By default it clones the latest release tag into `~/.git-flow` and installs from there (scripts → `~/.git-scripts/` plus a `VERSION` file, aliases linked from `~/.git-flow`, skill installed); `--dev` installs from the working copy instead. Releases are consumed by tag, so a tag must point at a commit on `main` and CHANGELOG.md must carry that version's section (shown by `update-flow`)

### Commit Workflow (`git c`)

Supports `-m <subject> [--body <text>] [--json]` for non-interactive use (AI agents/CI); `--json` requires `-m`.

**Interactive (default, no `-m`):**
1. Validates staged files exist
2. Extracts issue number from branch name (e.g., `feature/123_dark_mode` → `#123`)
3. Detects editor via `git var GIT_EDITOR`
4. Creates a temp file with a Conventional Commits template (CC types guide, branch info, staged stats as `#` comments)
5. Opens the editor; user writes the message
6. Strips `#` comment lines, validates non-empty, warns if not CC format
7. Injects `(ref #N)` into the subject line if issue number was found
8. Shows the final message and asks `Accept? [Y/n/e(dit)]` — Y=commit, n=cancel, e=reopen editor
9. Executes `git commit -m "$FULL_MSG"`

**Non-interactive (`-m`):** skips the editor/preview/confirm; still validates staged files and injects `(ref #N)`; outputs `{"status":"ok","branch":...,"sha":...,"message":...}` under `--json`.

### Merge Workflow (`git finish`)

1. Validates clean working directory
2. Refuses to run on `main`/`master`/`develop` (`on_protected_branch`) — these are not flow branches; re-deriving type/name from them would misroute merge/tag/cleanup. Also guarded a second time at the cleanup step: `main`/`master`/`develop` are never deleted regardless of computed type.
3. Parses branch type and name, extracts issue number
3. Resolves merge targets by branch type:
   - `feature/*`, `bugfix/*` → `develop` only
   - `release/*`, `hotfix/*` → `main`/`master` + `develop`, creates version tag, updates CHANGELOG
   - `support/*` → `main`/`master` only
4. Auto-generates a merge message: CC type prefix (`feat`/`fix`/`chore(release)` etc.) + subject from branch name + bullet-point commit list
5. Appends `Close #N` footer if issue number is present
6. Shows the message and asks `Accept? [Y/n/e(dit)]` — unlike `git c`, the edit path prompts inline (no editor re-open)
7. Updates CHANGELOG with today's date for release/hotfix, auto-commits — **requires** the version header (e.g., `## [1.0.0]`) to already exist in `CHANGELOG.md` without a date
8. Executes `git merge --no-ff` for each target
9. Creates annotated tag for release/hotfix
10. Prompts push to origin and branch deletion

### Utility Aliases (from `gitconfig-aliases.ini`)

- `git init-flow` — creates `develop` from `main`/`master` and pushes to origin
- `git start <type> <name> [--json] [--no-issue]` — creates `type/name` branch from the correct base (`develop` or `main`/`master`); for `feature`/`bugfix`, warns on stderr (non-fatal) if `<issue#>_` prefix is missing
- `git publish [--json]` — pushes the current branch to origin
- `git sync` — checks out `develop` and pulls
- `git st-flow` — lists all active GitFlow branches (`feature/`, `bugfix/`, etc.)
- `--json` flag — available on `git start`, `git publish`, `git finish`; suppresses human output, emits one structured JSON line, implies `--yes` on `git finish`; preferred for AI-agent / CI use

### Error Handling

Scripts use `set -euo pipefail`. They validate Git state (clean working tree, correct branch, commits present) before any operation.

## Code Style

- Bash 4.0+; use `[[ ]]` for conditionals, `$(...)` for substitution
- 2-space indentation
- Always quote variables (e.g., `"$VARIABLE"`) to prevent word splitting
- Prefer `printf` over `echo` for all user-facing output
- All user-facing strings in English
- ShellCheck must pass with no warnings before merging
- Follow Conventional Commits for commit messages in this repo itself
