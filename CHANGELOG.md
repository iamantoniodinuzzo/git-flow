# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.8.0] - 2026-12-06

### Upgrading from 0.7.1 or older
Those versions have no update check, so they cannot tell you this release exists. Reinstall **once** the old way (`git checkout main && git pull && bash install.sh`, or `.\install.bat` on Windows). From then on git-flow announces new releases and `git update-flow` installs them. (#23)

### Added
- Self-updating install (#23). `install.sh` now installs the latest release tag through a managed clone at `~/.git-flow` and records the installed version in `~/.git-scripts/VERSION`.
- `git update-flow [--check] [--yes] [--json]` shows the CHANGELOG between the installed and latest release, asks `Install? [Y/n]` and reinstalls from the new tag. Error codes `network_failed`, `no_releases`, `fetch_failed`, `install_failed`, `not_managed`.
- `git c`, `git start`, `git finish` and `git publish` print a one-line stderr notice when a newer release exists. The check is cached and refreshed in the background at most once every 24h; it is silent offline, with `--json`, in `dev` installs, when `CI` is set, and when `git config gitflow.updatecheck false`.
- `bash install.sh --dev` installs from the working copy (version `dev`, no update notices) for contributors.
- `.gitattributes` keeps `*.sh` and `*.ini` LF on checkout, so the managed clone works on Windows with `core.autocrlf=true`.
- `git start <type> <name> --worktree [<path>]` creates the branch in a new linked worktree (default `../<repo-dir>_wt_<name>`) cut from `origin/<base>`, leaving the main checkout untouched; `--json` adds `worktree`. New error codes `worktree_path_exists`, `worktree_add_failed`, `fetch_failed`.
- `git start` without `--worktree` inside a linked worktree fails with `in_linked_worktree` instead of a bare `checkout_failed`.
- `git finish` run inside a linked worktree merges where each target is checked out, removes the worktree and deletes the branch (`worktree_removed` in `--json`); `--keep-worktree` opts out. New error code `target_worktree_dirty`.
- Skill and docs: "Parallel work with worktrees" section.

### Changed
- `install.sh` replaces any link to another copy of `gitconfig-aliases.ini` in your global `include.path`, so only one copy is ever active. `install.bat` now forwards its arguments (e.g. `--dev`).

### Fixed
- `git finish` on `release`/`hotfix` now tags the merge commit on `main`/`master` instead of the one on `develop`, so the tag is reachable from `main` and a tag-triggered build no longer picks up unrelated `develop` work. Tags created by earlier versions are not moved. (#20)
- `gitconfig-aliases.ini` no longer contains a `[user]` block (`name = Your Name`) that overrode the installer's global git identity.

## [0.7.1] - 2026-10-06

### Fixed
- `git finish` now aborts the merge and returns to the flow branch on a merge conflict, leaving the target (`develop`/`main`) untouched; `merge_conflict` reports any targets already merged locally.

### Changed
- Docs and skill clarify that `Close #N` only auto-closes an issue when the merge lands on the repository's default branch.

## [0.7.0] - 2026-07-07

### Added
- `-m`/`--body`/`--json` non-interactive mode for `git c`, for AI-agent and CI use.
- `git start` warns (stderr, non-fatal) when a `feature`/`bugfix` branch name is missing its `<issue#>_` prefix; `--no-issue` silences the warning.
- `git finish` refuses to run on `main`/`master`/`develop` (`on_protected_branch`), preventing accidental merge/tag/deletion of protected branches.

## [0.6.0] - 2026-06-21

### Added
- `--json` flag on `git start`, `git publish`, and `git finish`: suppresses human-readable output and emits a single structured JSON line to stdout. `--json` implies `--yes` on `git finish`. Exit codes remain meaningful regardless of the flag. Designed for AI-agent flows, CI pipelines, and non-TTY contexts.
- `git start` and `git publish` extracted from inline aliases to dedicated scripts (`git-start-script.sh`, `git-publish-script.sh`), enabling proper flag parsing, structured error output, and idempotent install.
- Multi-issue branch support: branch names like `feature/44-45_description` now emit `Close #44, Close #45` in the merge message footer.
- Claude Code skill (`SKILL.md`) bundled in `.claude/skills/git-workflow/` and auto-installed to `~/.claude/skills/git-workflow/` by `install.sh` / `install.bat`. Gives Claude Code awareness of all aliases, branch routing rules, `--json` semantics, and lifecycle workflows.

## [0.5.0] - 2026-05-24

### Added
- `git finish --yes` / `git finish -y` flag: auto-accepts all prompts (merge message,
  push to origin, branch deletion) for non-TTY usage in CI pipelines and AI agents.
  Interactive behavior is unchanged when the flag is absent.

## [0.4.1] - 2026-05-16

### Fixed
- Added support for both `main` and `master` as default branches. The tool now dynamically detects which one exists instead of hardcoding `main`, fixing the "pathspec 'main' did not match" error in older or legacy repositories. 

## [0.4.0] - 2026-04-27

### Added
- `install.sh` — cross-platform install/update script; copies scripts to `~/.git-scripts/` and links `gitconfig-aliases.ini` via `git config --global include.path` (idempotent, works on macOS and Windows Git Bash).
- `install.bat` — Windows wrapper that auto-detects Git Bash from the `git` installation path and delegates to `install.sh`; allows running the installer from PowerShell or CMD without WSL.

### Changed
- `README.md` Installation section simplified: manual copy steps and gitconfig editing replaced by a single `.\install.bat` (Windows) or `bash install.sh` (macOS/Linux) command.

## [0.3.0] - 2026-04-19

### Changed
- `git c` no longer requires Gemini CLI — opens the user's editor with a Conventional Commits template including branch context and staged file summary. Issue references (`ref #N`) are still injected automatically.
- `git finish` no longer requires Gemini CLI — auto-generates a merge message from branch type, name, and commit history. Interactive confirmation workflow is preserved.

### Removed
- Gemini CLI is no longer a mandatory dependency. AI-powered message generation may return as an optional, user-configurable feature in a future release (see issue tracker).
- Removed `GEMINI.md` (Gemini-specific system instructions no longer applicable).

## [0.2.2] - 2026-04-11

### Added
- Repository settings configuration in `.github/settings.yml` (SEO description, topics).
- Official contact email (`iamantoniodinuzzo@gmail.com`) across `README.md`, `SECURITY.md`, and `gitconfig-aliases.ini`.

### Changed
- Removed outdated CI badges and links from `README.md`.

## [0.2.1] - 2026-04-11

### Added
- Interactive push to origin after successful branch finish.
- Enhanced branch cleanup with confirmation and optional force delete.
- Improved issue number extraction logic to prevent false positives (e.g., from version numbers like 0.2.0).
- Automatic push of tags for release and hotfix branches.

### Fixed
- ShellCheck warnings in scripts for better reliability.
- MarkdownLint warnings in documentation.

## [0.2.0] - 2026-04-11

### Added
- `git init-flow` alias to initialize GitFlow from a `main`-only repo
- `git start <type> <name>` alias to create branches from the correct base
- `git finish` alias with AI-generated merge commit via Gemini CLI
- `git publish`, `git st-flow`, `git sync` utility aliases
- Automatic `Close #N` reference appended to merge commit messages
- Automatic tag creation on `release` and `hotfix` branch finish
- `CONTRIBUTING.md` with branching, commit, and PR conventions
- `docs/documentation.md` with full script behavior reference

### Changed
- User identity configuration moved to `gitconfig-aliases.ini` with clear placeholders

## [0.1.0] - 2026-04-01

### Added
- Initial `git c` alias with Gemini CLI-powered commit message generation
- Conventional Commits format enforcement in the AI prompt
- Automatic `ref #N` issue reference extracted from branch name
- Interactive confirmation prompt (accept / cancel / edit)
