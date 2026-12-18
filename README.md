# Ubuntu Workspace Care

A collection of lightweight, pure-bash scripts for maintaining an efficient Ubuntu workspace.

## Features
- **Pure Bash Scripts**: Minimal dependencies, based on "Pure Bash Bible" techniques.
- **Resource Monitor**: Track CPU load, memory usage, and disk space without external tools.
- **Git Sweep**: Recursively check the status of all git repositories in your workspace.
- **Auto-Backup**: Timestamped archives of your configuration files.
- **Maintenance Tools**: Scripts for system diagnostics and cleanup.

## Getting Started
1. **Explore the scripts**: Check `scripts/` directory.
2. **Run a system check**:
   ```bash
   bash scripts/system_status.sh
   ```
3. **Monitor resources**:
   ```bash
   bash scripts/monitor_resources.sh
   ```
4. **Git Workspace Audit**:
   ```bash
   bash scripts/git_sweep.sh
   ```
5. **Clean up your workspace**:
   ```bash
   bash scripts/clean_workspace.sh
   ```
6. **Backup configuration**:
   ```bash
   bash scripts/backup_config.sh
   ```
7. **Configure dual Git & SSH identities (Work in `~/Projects`, Personal in `~/Workspace`)**:
   ```bash
   bash scripts/setup_git_ssh.sh
   ```

## Directory Structure
- `scripts/`: Pure bash scripts for system care.
- `backups/`: Location for configuration backups.
- `prompts/`: Reusable templates for daily and weekly tasks.
- `workflows/`: Documented procedures for complex operations.

---
Inspired by [Pure Bash Bible](https://github.com/dylanaraps/pure-bash-bible)

## Pure Bash Mastery

This project contains scripts, prompts, and workflows for efficient workspace management on Ubuntu. The main feature is the maximum use of built-in Bash capabilities without calling external utilities like `cat`, `grep`, `awk`, `sed`, etc.

### Key Skills
- **Parameter Expansion:** `${var#pattern}`, `${var//pattern/replacement}`.
- **Reading files without `cat`:** `data=$(<file)` or `mapfile`.
- **Globbing:** `shopt -s globstar` instead of `find`.
- **Built-in Arithmetic:** `((...))`.

### New Scripts
- `organize_downloads.sh` — Sort files by extension.
- `clean_cache.sh` — Clear cache and trash.
- `sys_monitor.sh` — Lightweight CPU and memory monitor.
