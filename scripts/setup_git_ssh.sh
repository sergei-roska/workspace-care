#!/usr/bin/env bash
set -euo pipefail

# setup_git_ssh.sh
# Configures dual Git & SSH identities (Work + Personal) on Ubuntu:
#   - Work identity (GitHub + Bitbucket) active inside ~/Projects/
#   - Personal identity (GitHub) active inside ~/Workspace/
# Idempotent: safe to re-run, preserves existing SSH keys and unrelated config.

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

WORK_DIR="$HOME/Projects"
PERSONAL_DIR="$HOME/Workspace"
WORK_NAME=""
WORK_EMAIL=""
PERSONAL_NAME=""
PERSONAL_EMAIL=""
DRY_RUN=false
NO_PASSPHRASE=false

BLOCK_START="# >>> workspace-care git-ssh >>>"
BLOCK_END="# <<< workspace-care git-ssh <<<"

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") [OPTIONS]" \
        "" \
        "Configures separate Work (GitHub + Bitbucket) and Personal (GitHub) Git/SSH profiles." \
        "" \
        "Options:" \
        "  --work-name NAME          Git user.name for work repos (~/Projects)" \
        "  --work-email EMAIL        Git user.email for work repos (~/Projects)" \
        "  --personal-name NAME      Git user.name for personal repos (~/Workspace)" \
        "  --personal-email EMAIL    Git user.email for personal repos (~/Workspace)" \
        "  --work-dir DIR            Work directory (default: \$HOME/Projects)" \
        "  --personal-dir DIR        Personal directory (default: \$HOME/Workspace)" \
        "  --no-passphrase           Generate SSH keys with an empty passphrase" \
        "  --dry-run                 Preview actions without modifying files" \
        "  -h, --help                Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --work-name)
            WORK_NAME="${2:?Missing value for --work-name}"
            shift 2
            ;;
        --work-email)
            WORK_EMAIL="${2:?Missing value for --work-email}"
            shift 2
            ;;
        --personal-name)
            PERSONAL_NAME="${2:?Missing value for --personal-name}"
            shift 2
            ;;
        --personal-email)
            PERSONAL_EMAIL="${2:?Missing value for --personal-email}"
            shift 2
            ;;
        --work-dir)
            WORK_DIR="${2:?Missing value for --work-dir}"
            shift 2
            ;;
        --personal-dir)
            PERSONAL_DIR="${2:?Missing value for --personal-dir}"
            shift 2
            ;;
        --no-passphrase)
            NO_PASSPHRASE=true
            shift
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
    esac
done

for bin in git ssh-keygen; do
    if ! check_bin "$bin"; then
        log_error "Required command '$bin' not found. Please install it first."
        exit 1
    fi
done

prompt_if_empty() {
    local var_name="$1"
    local prompt_text="$2"
    local current_val="${!var_name}"

    if [[ -z "$current_val" ]]; then
        read -r -p "$prompt_text: " current_val
        current_val="$(trim_string "$current_val")"
        if [[ -z "$current_val" ]]; then
            log_error "Value for $var_name cannot be empty."
            exit 1
        fi
        printf -v "$var_name" '%s' "$current_val"
    fi
}

prompt_if_empty WORK_NAME "Work Git user.name (for $WORK_DIR)"
prompt_if_empty WORK_EMAIL "Work Git user.email (GitHub & Bitbucket)"
prompt_if_empty PERSONAL_NAME "Personal Git user.name (for $PERSONAL_DIR)"
prompt_if_empty PERSONAL_EMAIL "Personal Git user.email (GitHub)"

# Normalize directory paths: strip trailing slash, then build gitdir pattern with trailing slash
WORK_DIR="${WORK_DIR%/}"
PERSONAL_DIR="${PERSONAL_DIR%/}"

to_gitdir_pattern() {
    local dir="$1"
    if [[ "$dir" == "$HOME"/* ]]; then
        printf '~/%s/\n' "${dir#"$HOME"/}"
    else
        printf '%s/\n' "$dir"
    fi
}

WORK_GITDIR="$(to_gitdir_pattern "$WORK_DIR")"
PERSONAL_GITDIR="$(to_gitdir_pattern "$PERSONAL_DIR")"

SSH_DIR="$HOME/.ssh"
SSH_CONFIG="$SSH_DIR/config"
WORK_KEY="$SSH_DIR/id_ed25519_work"
PERSONAL_KEY="$SSH_DIR/id_ed25519_personal"
GITCONFIG_WORK="$HOME/.gitconfig-work"
GITCONFIG_PERSONAL="$HOME/.gitconfig-personal"

backup_file() {
    local target="$1"
    if [[ -f "$target" ]]; then
        local stamp
        stamp="$(get_current_date "%Y%m%d_%H%M%S")"
        cp -- "$target" "${target}.bak.${stamp}"
        log_info "Backed up $target -> ${target}.bak.${stamp}"
    fi
}

ensure_ssh_key() {
    local key_path="$1"
    local email="$2"
    local label="$3"

    if [[ -f "$key_path" ]]; then
        log_info "SSH key for $label already exists: $key_path (keeping existing key)"
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_info "[dry-run] Would generate ed25519 SSH key: $key_path ($email)"
        return 0
    fi

    log_info "Generating ed25519 SSH key for $label ($email)..."
    if [[ "$NO_PASSPHRASE" == true ]]; then
        ssh-keygen -t ed25519 -C "$email" -f "$key_path" -N ""
    else
        ssh-keygen -t ed25519 -C "$email" -f "$key_path"
    fi
    chmod 600 "$key_path"
    chmod 644 "${key_path}.pub"
}

update_ssh_config() {
    local managed_block
    IFS= read -r -d '' managed_block <<EOF || true
$BLOCK_START
# Work: Bitbucket uses the work key automatically
Host bitbucket.org
    HostName bitbucket.org
    User git
    IdentityFile ~/.ssh/id_ed25519_work
    IdentitiesOnly yes

# Work: GitHub alias (useful for manual ssh tests or explicit clones)
Host github-work
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_ed25519_work
    IdentitiesOnly yes

# Personal: GitHub alias (useful for manual ssh tests or explicit clones)
Host github-personal
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_ed25519_personal
    IdentitiesOnly yes
$BLOCK_END
EOF

    if [[ "$DRY_RUN" == true ]]; then
        log_info "[dry-run] Would update managed block in $SSH_CONFIG"
        return 0
    fi

    backup_file "$SSH_CONFIG"

    local new_content=""
    local in_block=false
    if [[ -f "$SSH_CONFIG" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            if [[ "$line" == "$BLOCK_START" ]]; then
                in_block=true
                continue
            fi
            if [[ "$line" == "$BLOCK_END" ]]; then
                in_block=false
                continue
            fi
            if [[ "$in_block" == false ]]; then
                new_content+="${line}"$'\n'
            fi
        done < "$SSH_CONFIG"
    fi

    # Trim trailing newlines to avoid accumulating blank lines across re-runs
    while [[ "$new_content" == *$'\n' ]]; do
        new_content="${new_content%$'\n'}"
    done

    if [[ -n "$new_content" ]]; then
        new_content+=$'\n\n'
    fi
    new_content+="${managed_block}"$'\n'

    printf '%s' "$new_content" > "$SSH_CONFIG"
    chmod 600 "$SSH_CONFIG"
    log_info "Updated $SSH_CONFIG"
}

configure_git() {
    if [[ "$DRY_RUN" == true ]]; then
        log_info "[dry-run] Would write $GITCONFIG_WORK ($WORK_NAME <$WORK_EMAIL>)"
        log_info "[dry-run] Would write $GITCONFIG_PERSONAL ($PERSONAL_NAME <$PERSONAL_EMAIL>)"
        log_info "[dry-run] Would configure ~/.gitconfig with includeIf for $WORK_GITDIR and $PERSONAL_GITDIR"
        return 0
    fi

    backup_file "$HOME/.gitconfig"

    # Work profile
    git config --file "$GITCONFIG_WORK" user.name "$WORK_NAME"
    git config --file "$GITCONFIG_WORK" user.email "$WORK_EMAIL"
    git config --file "$GITCONFIG_WORK" core.sshCommand "ssh -i ~/.ssh/id_ed25519_work -o IdentitiesOnly=yes"
    log_info "Configured $GITCONFIG_WORK"

    # Personal profile
    git config --file "$GITCONFIG_PERSONAL" user.name "$PERSONAL_NAME"
    git config --file "$GITCONFIG_PERSONAL" user.email "$PERSONAL_EMAIL"
    git config --file "$GITCONFIG_PERSONAL" core.sshCommand "ssh -i ~/.ssh/id_ed25519_personal -o IdentitiesOnly=yes"
    log_info "Configured $GITCONFIG_PERSONAL"

    # Global defaults & conditional includes
    git config --global init.defaultBranch main
    git config --global pull.rebase true
    git config --global fetch.prune true

    git config --global "includeIf.gitdir:${WORK_GITDIR}.path" "~/.gitconfig-work"
    git config --global "includeIf.gitdir:${PERSONAL_GITDIR}.path" "~/.gitconfig-personal"

    # Helper aliases for cloning with the right key while keeping clean git@github.com URLs
    git config --global alias.clone-work '!git -c core.sshCommand="ssh -i ~/.ssh/id_ed25519_work -o IdentitiesOnly=yes" clone'
    git config --global alias.clone-personal '!git -c core.sshCommand="ssh -i ~/.ssh/id_ed25519_personal -o IdentitiesOnly=yes" clone'

    log_info "Updated $HOME/.gitconfig"
}

# 1. Create workspace directories
if [[ "$DRY_RUN" == true ]]; then
    log_info "[dry-run] Would ensure directories exist: $WORK_DIR, $PERSONAL_DIR, $SSH_DIR"
else
    mkdir -p "$WORK_DIR" "$PERSONAL_DIR" "$SSH_DIR"
    chmod 700 "$SSH_DIR"
    log_info "Ensured directories exist: $WORK_DIR, $PERSONAL_DIR, $SSH_DIR"
fi

# 2. Generate SSH keys
ensure_ssh_key "$WORK_KEY" "$WORK_EMAIL" "work"
ensure_ssh_key "$PERSONAL_KEY" "$PERSONAL_EMAIL" "personal"

# 3. Configure SSH
update_ssh_config

# 4. Configure Git
configure_git

printf -- "========================================================\n"
log_info "Setup complete!"
printf -- "========================================================\n"

if [[ "$DRY_RUN" == false ]]; then
    printf "\nAdd these public keys to your accounts:\n\n"
    printf "1) WORK key -> GitHub (work account) & Bitbucket:\n"
    printf "   %s\n\n" "$(< "${WORK_KEY}.pub")"
    printf "2) PERSONAL key -> GitHub (personal account):\n"
    printf "   %s\n\n" "$(< "${PERSONAL_KEY}.pub")"
    printf "Verify SSH connections:\n"
    printf "   ssh -T git@github-work\n"
    printf "   ssh -T git@bitbucket.org\n"
    printf "   ssh -T git@github-personal\n\n"
    printf "Cloning repos (keeps standard git@github.com URLs):\n"
    printf "   cd %s && git clone-work git@github.com:org/repo.git\n" "$WORK_DIR"
    printf "   cd %s && git clone-personal git@github.com:user/repo.git\n" "$PERSONAL_DIR"
    printf "   cd %s && git clone git@bitbucket.org:team/repo.git\n" "$WORK_DIR"
fi
