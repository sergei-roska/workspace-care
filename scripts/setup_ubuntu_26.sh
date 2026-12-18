#!/usr/bin/env bash
set -euo pipefail

# setup_ubuntu_26.sh
# Idempotent post-install bootstrap for Ubuntu 26.04 LTS (Resolute Raccoon)
# tailored for Code-First web & Drupal development (Docker Engine, DDEV, CLI tools,
# proactive disk limits, and ~/Projects + ~/Workspace layout).

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

DRY_RUN=false
SKIP_DOCKER=false
SKIP_DDEV=false
SKIP_DISK_CAPS=false

CORE_PACKAGES=(
    ca-certificates
    curl
    gnupg
    git
    jq
    ripgrep
    fd-find
    fzf
    tmux
    htop
    tree
    unzip
    build-essential
    shellcheck
    libnss3-tools
)

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") [OPTIONS]" \
        "" \
        "Post-install bootstrap for Ubuntu 26.04 LTS (Code-First Web/Drupal workstation)." \
        "" \
        "Options:" \
        "  --dry-run          Show planned actions without executing changes" \
        "  --skip-docker      Skip Docker Engine + Compose + Buildx installation" \
        "  --skip-ddev        Skip DDEV + mkcert installation" \
        "  --skip-disk-caps   Skip journald/snap/docker log size caps" \
        "  -h, --help         Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)        DRY_RUN=true; shift ;;
        --skip-docker)    SKIP_DOCKER=true; shift ;;
        --skip-ddev)      SKIP_DDEV=true; shift ;;
        --skip-disk-caps) SKIP_DISK_CAPS=true; shift ;;
        -h|--help)        usage; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
    esac
done

run_cmd() {
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

# Detect OS info in pure bash
OS_ID="unknown"
OS_VERSION="unknown"
OS_CODENAME="resolute"
if [[ -r /etc/os-release ]]; then
    while IFS='=' read -r key val; do
        val="${val#\"}"
        val="${val%\"}"
        case "$key" in
            ID)               OS_ID="$val" ;;
            VERSION_ID)       OS_VERSION="$val" ;;
            UBUNTU_CODENAME)  OS_CODENAME="$val" ;;
            VERSION_CODENAME) [[ -z "$OS_CODENAME" ]] && OS_CODENAME="$val" ;;
        esac
    done < /etc/os-release
fi

log_info "Detected OS: $OS_ID $OS_VERSION ($OS_CODENAME)"
if [[ "$OS_ID" != "ubuntu" ]]; then
    log_warn "This script is designed for Ubuntu 26.04 LTS (detected: $OS_ID $OS_VERSION)."
fi

if [[ "$DRY_RUN" == false ]] && ! check_bin "sudo"; then
    log_error "'sudo' is required for system package installation."
    exit 1
fi

install_core_packages() {
    log_info "Phase 1/5: Installing Code-First CLI packages..."
    run_cmd sudo apt-get update -qq
    run_cmd sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "${CORE_PACKAGES[@]}"

    # Ubuntu ships fd-find as 'fdfind'; expose 'fd' in ~/bin for consistency
    if check_bin "fdfind" && ! check_bin "fd"; then
        run_cmd mkdir -p "$HOME/bin"
        run_cmd ln -sf "$(command -v fdfind)" "$HOME/bin/fd"
        log_ok "Linked fdfind -> $HOME/bin/fd"
    fi
}

install_docker() {
    if [[ "$SKIP_DOCKER" == true ]]; then
        log_info "Phase 2/5: Skipping Docker Engine (--skip-docker)."
        return 0
    fi

    log_info "Phase 2/5: Setting up Docker Engine (official DEB822 repository)..."
    local arch
    arch="$(dpkg --print-architecture)"

    if ! check_bin "docker"; then
        run_cmd sudo install -m 0755 -d /etc/apt/keyrings
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run] Download Docker GPG key -> /etc/apt/keyrings/docker.asc\n'
            printf '[dry-run] Write DEB822 repo -> /etc/apt/sources.list.d/docker.sources (Suites: %s, Arch: %s)\n' "$OS_CODENAME" "$arch"
        else
            sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
            sudo chmod a+r /etc/apt/keyrings/docker.asc
            printf 'Types: deb\nURIs: https://download.docker.com/linux/ubuntu\nSuites: %s\nComponents: stable\nArchitectures: %s\nSigned-By: /etc/apt/keyrings/docker.asc\n' \
                "$OS_CODENAME" "$arch" | sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
        fi
        run_cmd sudo apt-get update -qq
        run_cmd sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y \
            docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
        log_ok "Docker Engine installed."
    else
        log_ok "Docker already installed: $(docker --version)"
    fi

    # Add current user to docker group for rootless CLI usage
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] Ensure user %s is in docker group\n' "$USER"
    else
        if ! id -nG "$USER" | grep -qw "docker" 2>/dev/null; then
            sudo usermod -aG docker "$USER"
            log_warn "Added $USER to 'docker' group. Log out and back in (or run 'newgrp docker') to apply."
        fi
    fi

    # Cap Docker container logs to prevent runaway disk usage
    if [[ "$SKIP_DISK_CAPS" == false ]]; then
        if [[ ! -f /etc/docker/daemon.json ]]; then
            if [[ "$DRY_RUN" == true ]]; then
                printf '[dry-run] Write /etc/docker/daemon.json with json-file log rotation (10m x 3)\n'
            else
                sudo mkdir -p /etc/docker
                printf '{\n  "log-driver": "json-file",\n  "log-opts": {\n    "max-size": "10m",\n    "max-file": "3"\n  }\n}\n' \
                    | sudo tee /etc/docker/daemon.json >/dev/null
                sudo systemctl restart docker || true
                log_ok "Configured Docker log rotation in /etc/docker/daemon.json"
            fi
        else
            log_info "/etc/docker/daemon.json already exists; leaving untouched."
        fi
    fi
}

install_ddev() {
    if [[ "$SKIP_DDEV" == true ]]; then
        log_info "Phase 3/5: Skipping DDEV (--skip-ddev)."
        return 0
    fi

    log_info "Phase 3/5: Setting up DDEV (official 2026 DEB822 repository)..."
    if ! check_bin "ddev"; then
        run_cmd sudo install -m 0755 -d /etc/apt/keyrings
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run] Download DDEV GPG key -> /etc/apt/keyrings/ddev.asc\n'
            printf '[dry-run] Write DEB822 repo -> /etc/apt/sources.list.d/ddev.sources\n'
        else
            curl -fsSL https://packages.ddev.com/public/gpg.key | sudo tee /etc/apt/keyrings/ddev.asc >/dev/null
            sudo chmod a+r /etc/apt/keyrings/ddev.asc
            printf 'Types: deb\nURIs: https://packages.ddev.com/public/deb/ubuntu\nSuites: stable\nComponents: main\nSigned-By: /etc/apt/keyrings/ddev.asc\n' \
                | sudo tee /etc/apt/sources.list.d/ddev.sources >/dev/null
        fi
        run_cmd sudo apt-get update -qq
        run_cmd sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y ddev
        log_ok "DDEV installed."
    else
        log_ok "DDEV already installed: $(ddev --version)"
    fi

    if check_bin "mkcert" || [[ "$DRY_RUN" == true ]]; then
        run_cmd mkcert -install
    fi
}

configure_disk_caps() {
    if [[ "$SKIP_DISK_CAPS" == true ]]; then
        log_info "Phase 4/5: Skipping proactive disk caps (--skip-disk-caps)."
        return 0
    fi

    log_info "Phase 4/5: Configuring proactive disk limits (journald & snapd)..."

    # Cap systemd journald to 200M permanently
    local journal_dropin="/etc/systemd/journald.conf.d/99-workspace-care.conf"
    if [[ ! -f "$journal_dropin" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run] Write %s (SystemMaxUse=200M)\n' "$journal_dropin"
        else
            sudo mkdir -p /etc/systemd/journald.conf.d
            printf '[Journal]\nSystemMaxUse=200M\nMaxRetentionSec=14day\n' \
                | sudo tee "$journal_dropin" >/dev/null
            sudo systemctl restart systemd-journald || true
            log_ok "Capped systemd-journald at 200M / 14 days."
        fi
    else
        log_ok "journald cap already configured ($journal_dropin)."
    fi

    # Limit snap revision retention to 2
    if check_bin "snap"; then
        run_cmd sudo snap set system refresh.retain=2 || true
        log_ok "Set snap refresh.retain=2."
    fi
}

setup_directories() {
    log_info "Phase 5/5: Ensuring Code-First workspace directories..."
    run_cmd mkdir -p "$HOME/Projects" "$HOME/Workspace" "$HOME/bin"
    log_ok "Directories ready: ~/Projects (Work), ~/Workspace (Personal), ~/bin"
}

install_core_packages
install_docker
install_ddev
configure_disk_caps
setup_directories

printf -- "========================================================\n"
log_ok "Ubuntu 26.04 bootstrap complete!"
printf -- "========================================================\n"
printf "Recommended next steps:\n"
printf "  1. Configure dual Git & SSH profiles (Work + Personal):\n"
printf "     bash scripts/setup_git_ssh.sh\n"
printf "  2. Verify the entire workstation health:\n"
printf "     bash scripts/workspace_doctor.sh\n"
