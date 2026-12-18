# AGENTS.md — Workspace Care

Operational guide for AI coding agents (Google Antigravity `agy` CLI, Claude Code, Codex, Cursor) working in this repository.

## Project Purpose
Pure-Bash (Bash 5.2+) automation toolkit for **Ubuntu 26.04 LTS** workstations in a **Code-First** style (Drupal/DDEV, web projects, and AI-agent-friendly local CLI workflows).

## Repository Conventions
- **Branch-per-task**: Create a dedicated feature/fix branch for every task, commit, push, and leave merge + branch deletion to the repository owner.
- **Bash standards**:
  - Use `#!/usr/bin/env bash` and `set -euo pipefail`.
  - Prefer Pure Bash built-ins (parameter expansion, `[[ ... ]]`, `(( ... ))`, `read`, `printf`) over external utilities (`cat`, `sed`, `awk`, `grep`) wherever practical.
  - Source `scripts/lib/common.sh` using `SCRIPT_DIR="${BASH_SOURCE[0]%/*}"`.
  - Always quote variable expansions and use `--` before user/file arguments in `rm`, `mv`, `cp`, `rmdir`.
  - Use `var=$((expr))` instead of `((var=expr))` so `set -e` does not exit when the result is `0`.
- **Agent-friendly CLI contract**:
  - Every mutating script MUST support `--dry-run` (and destructive/cleanup scripts like `disk_rescue.sh` MUST default to dry-run unless `--apply` is passed).
  - Diagnostic and inspection scripts SHOULD support `--json` with deterministic exit codes (`0` = ok, `2` = warning, `1` = error).
  - Never hardcode personal emails, tokens, or credentials in tracked files.

## Key Commands for Agents
- Check workstation health (JSON): `bash scripts/workspace_doctor.sh --json`
- Audit disk pressure (safe dry-run JSON): `bash scripts/disk_rescue.sh --json`
- Snapshot any project before editing: `bash scripts/project_context.sh --json /path/to/repo`
- Manage parallel worktrees: `bash scripts/worktree_mgr.sh list --json`

## Verification Before Commit
Run syntax checks on all scripts (and `shellcheck` if installed):
```bash
for f in *.sh scripts/*.sh scripts/lib/*.sh; do bash -n "$f"; done
```
Test mutating scripts in an isolated temporary `HOME` (`mktemp -d`) or with `--dry-run` before pushing.
