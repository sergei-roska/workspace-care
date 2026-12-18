# Ubuntu Workspace Care (Ubuntu 26.04 LTS · Code-First · AI-Agent Ready)

A lightweight, **Pure Bash** toolkit for setting up, maintaining, and rescuing an **Ubuntu 26.04 LTS (Resolute Raccoon)** developer workstation. Built for **Code-First** web & Drupal development (Docker Engine + DDEV) and designed to be equally ergonomic for **humans** and **AI coding agents** (such as Google Antigravity `agy` CLI).

## Core Principles
- **Pure Bash 5.2+**: Strict mode (`set -euo pipefail`), minimal external dependencies, modern DEB822 APT repos.
- **Safe by Default**: Idempotent scripts, automatic config backups, `--dry-run` everywhere (`disk_rescue.sh` defaults to read-only audit until `--apply` is passed).
- **AI-Agent Friendly**: Machine-readable `--json` outputs, deterministic exit codes (`0` ok / `2` warning / `1` error), and an [`AGENTS.md`](AGENTS.md) operational map.
- **Dual Identity Separation**: Automatic Git/SSH isolation between **Work** (`~/Projects` — GitHub & Bitbucket) and **Personal** (`~/Workspace` — GitHub).

---

## Script Catalog

### 1. Post-Install & Identity Setup (Ubuntu 26.04 LTS)

| Script | What it does | When to use | Example |
| :--- | :--- | :--- | :--- |
| [`scripts/setup_ubuntu_26.sh`](scripts/setup_ubuntu_26.sh) | Installs core Code-First CLI tools (`git`, `jq`, `ripgrep`, `fd`, `fzf`, `tmux`, `shellcheck`), official **Docker Engine** (DEB822 + log rotation), **DDEV** + `mkcert`, caps `journald`/`snapd` disk usage, and creates `~/Projects` & `~/Workspace`. | Right after a fresh Ubuntu 26.04 LTS install (safe to re-run). | `bash scripts/setup_ubuntu_26.sh --dry-run` |
| [`scripts/setup_git_ssh.sh`](scripts/setup_git_ssh.sh) | Generates two `ed25519` SSH keys (`work` & `personal`), updates `~/.ssh/config` (`bitbucket.org`, `github-work`, `github-personal`), and configures `~/.gitconfig` with `includeIf` for `~/Projects/` and `~/Workspace/` plus `git clone-work` / `git clone-personal` aliases. | After bootstrap, or when onboarding a new machine with dual GitHub/Bitbucket accounts. | `bash scripts/setup_git_ssh.sh` |

### 2. Disk Rescue & System Maintenance

| Script | What it does | When to use | Example |
| :--- | :--- | :--- | :--- |
| [`scripts/disk_rescue.sh`](scripts/disk_rescue.sh) | Audits and safely reclaims disk space across `journald`, `apt`, disabled `snap` revisions, Docker images/buildx cache (preserves volumes!), dev caches (`composer`, `npm`, `pnpm`, `pip`), and Trash. Can scan heavy `node_modules`/`vendor` dirs (`--scan-projects`). | When disk usage is high (>80%) or during monthly maintenance. Defaults to dry-run! | `bash scripts/disk_rescue.sh --scan-projects` <br> `bash scripts/disk_rescue.sh --apply --deep` |
| [`scripts/clean_workspace.sh`](scripts/clean_workspace.sh) | Removes temporary files (`*.log`, `*.tmp`, `*~`, `.DS_Store`), empty directories (dotfile-aware), and backups older than 7 days in the current directory. | Periodic cleanup inside a project folder. | `bash scripts/clean_workspace.sh` |
| [`scripts/backup_config.sh`](scripts/backup_config.sh) | Creates a timestamped `.tar.gz` archive of `scripts/` and `prompts/` in `backups/`. | Before major local refactors or weekly reviews. | `bash scripts/backup_config.sh` |

### 3. Diagnostics & AI-Agent (`agy` CLI) Helpers

| Script | What it does | When to use | Example |
| :--- | :--- | :--- | :--- |
| [`scripts/workspace_doctor.sh`](scripts/workspace_doctor.sh) | Single-command workstation health check: OS/kernel, disk & inode pressure, RAM, core CLI tools, Docker, DDEV, `agy` CLI, and dual Git/SSH profiles. | After setup, before starting a sprint, or as an AI agent pre-flight check. | `bash scripts/workspace_doctor.sh --json` |
| [`scripts/project_context.sh`](scripts/project_context.sh) | Produces a compact, token-efficient Markdown or `--json` summary of any repo: detected stack (Drupal/DDEV/Composer/Node/Docker), git branch/dirty state/email, recent commits, and available Composer/npm scripts. | When jumping into a project after a break or handing a repo to `agy` CLI. | `bash scripts/project_context.sh --json ~/Projects/my-site` |
| [`scripts/worktree_mgr.sh`](scripts/worktree_mgr.sh) | Creates, lists (`--json`), removes, and prunes sibling Git worktrees (`../<repo>-wt-<branch>`) for parallel feature work or parallel AI subagent experiments without stashing. | When running parallel tasks, PR reviews, or multi-agent experiments. | `bash scripts/worktree_mgr.sh create feat/experiment main` |
| [`scripts/git_sweep.sh`](scripts/git_sweep.sh) | Recursively scans subdirectories for `.git/` repos and reports `[CLEAN]` or `[CHANGES]` with short status. | End-of-day / weekly audit across `~/Projects` or `~/Workspace`. | `bash scripts/git_sweep.sh` |

### 4. Drupal & DDEV Code-First Workflow

| Script | What it does | When to use | Example |
| :--- | :--- | :--- | :--- |
| [`scripts/drupal_care.sh`](scripts/drupal_care.sh) | Code-First DDEV + Drupal helper with subcommands: `status` (`--json`), `snapshot [label]`, `sync` (`composer install` → `drush updb` → `drush cim` → `drush cr`), `audit`, and `fresh`. | Daily Drupal development, before/after switching branches or running AI refactors. | `bash scripts/drupal_care.sh snapshot pre-upgrade` <br> `bash scripts/drupal_care.sh sync --dry-run` |

### 5. Lightweight Monitoring & Standalone Utilities

| Script | What it does | When to use | Example |
| :--- | :--- | :--- | :--- |
| [`scripts/system_status.sh`](scripts/system_status.sh) | Quick host, OS, architecture, date, uptime, and Git check. | Quick sanity check in any shell. | `bash scripts/system_status.sh` |
| [`scripts/monitor_resources.sh`](scripts/monitor_resources.sh) | Displays uptime, CPU load average, memory/swap from `/proc`, and `/home` disk usage. | Checking resource load during heavy builds. | `bash scripts/monitor_resources.sh` |
| [`sys_monitor.sh`](sys_monitor.sh) | Standalone zero-dependency `/proc` monitor (uptime, load, RAM %). | Minimal quick check without sourcing `common.sh`. | `bash sys_monitor.sh` |
| [`clean_cache.sh`](clean_cache.sh) | Standalone user `~/.cache` and Trash cleaner. | Quick user-only cache clear without `sudo`. | `bash clean_cache.sh` |
| [`organize_downloads.sh`](organize_downloads.sh) | Sorts files in `~/Downloads` (or a given dir) into subfolders by lowercase extension. | Tidying up a cluttered Downloads folder. | `bash organize_downloads.sh ~/Downloads` |

---

## Mini-Guide: Common Scenarios

### Scenario A: Brand-New Ubuntu 26.04 LTS Machine
```bash
# 1. Preview and run the Ubuntu 26.04 bootstrap (Docker Engine, DDEV, CLI tools, disk caps)
bash scripts/setup_ubuntu_26.sh --dry-run
bash scripts/setup_ubuntu_26.sh

# 2. Configure dual Work (~/Projects) & Personal (~/Workspace) Git + SSH profiles
bash scripts/setup_git_ssh.sh
# -> Copy the printed public keys into GitHub (Work), Bitbucket (Work), and GitHub (Personal)

# 3. Verify everything is green
bash scripts/workspace_doctor.sh
```

### Scenario B: "Disk Full!" Emergency Rescue
```bash
# 1. Safe read-only audit first (shows APT, journald, snaps, Docker, dev caches + heavy node_modules/vendor)
bash scripts/disk_rescue.sh --scan-projects

# 2. Standard safe cleanup (journald >7d, apt, disabled snaps, dangling Docker images, Trash)
bash scripts/disk_rescue.sh --apply

# 3. Deep cleanup if you still need GBs back (unused Docker images/buildx + composer/npm/pnpm/pip caches)
# Note: Active Docker/DDEV database volumes are NEVER deleted automatically.
bash scripts/disk_rescue.sh --apply --deep
```

### Scenario C: Working with Dual Git Identities
- **Work repos (GitHub / Bitbucket)** live in `~/Projects/`:
  ```bash
  cd ~/Projects
  git clone-work git@github.com:agency-org/client-site.git
  git clone git@bitbucket.org:agency-team/legacy-app.git
  ```
- **Personal repos (GitHub)** live in `~/Workspace/`:
  ```bash
  cd ~/Workspace
  git clone-personal git@github.com:your-user/side-project.git
  ```
- Once cloned, standard `git pull`, `git push`, and `git commit` automatically use the right email and SSH key based on the folder.

### Scenario D: Code-First Drupal + DDEV + AI Agent (`agy` CLI)
```bash
# 1. Inside a Drupal repo: snapshot the DB before letting an agent refactor
bash ~/Workspace/workspace-care/scripts/drupal_care.sh snapshot pre-refactor

# 2. Give an AI agent instant, low-token project context
bash ~/Workspace/workspace-care/scripts/project_context.sh --json .

# 3. Spin up an isolated sibling worktree for a parallel task or experiment
bash ~/Workspace/workspace-care/scripts/worktree_mgr.sh create feat/new-module main

# 4. After pulling changes from teammates, sync dependencies + DB + config
bash ~/Workspace/workspace-care/scripts/drupal_care.sh sync
```

---

## Directory Structure
- `scripts/` — Core automation suite (`setup_*`, `disk_rescue.sh`, `workspace_doctor.sh`, `project_context.sh`, `drupal_care.sh`, `worktree_mgr.sh`, etc.).
- `scripts/lib/common.sh` — Shared Pure Bash helper library (logging, JSON escaping, byte formatting, `/proc` readers).
- `prompts/` — Reusable templates for daily standups and weekly reviews.
- `AGENTS.md` — Operational rules and CLI contract for AI coding agents.
- `backups/` — Destination for configuration archives (git-ignored).

---
Inspired by [Pure Bash Bible](https://github.com/dylanaraps/pure-bash-bible)
