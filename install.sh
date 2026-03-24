#!/usr/bin/env bash

set -e

# config
INSTALL_DIR="$HOME/.local"
BIN_DIR="$HOME/.local/bin"
DRIVE_PATH_KEYS="/run/media/faim/drive/.ssh/"

log() {
    echo -e "\n[+] $1\n"
}

command_exists() {
    command -v "$1" &>/dev/null
}

pkg_installed() {
    pacman -Qi "$1" &>/dev/null
}

install_yay_helper() {
    if command -v yay &>/dev/null; then
        log "yay already installed"
        return
    fi

    log "Installing yay (AUR helper)..."

    install_pacman base-devel git

    TMP_DIR=$(mktemp -d)
    cd "$TMP_DIR"

    git clone https://aur.archlinux.org/yay.git
    cd yay

    makepkg -si --noconfirm

    cd ~
    rm -rf "$TMP_DIR"

    log "yay installed successfully"
}

install_pacman() {
    for pkg in "$@"; do
        if ! pkg_installed "$pkg"; then
            log "Installing $pkg..."
            sudo pacman -S --noconfirm --needed "$pkg"
        else
            log "$pkg already installed"
        fi
    done
}

install_yay() {
    for pkg in "$@"; do
        if ! yay -Qi "$pkg" &>/dev/null; then
            log "Installing AUR package $pkg..."
            yay -S --noconfirm "$pkg"
        else
            log "$pkg already installed (AUR)"
        fi
    done
}

update_system() {
    log "Updating system..."
    sudo pacman -Syu --noconfirm
}

install_languages() {
    log "Installing development environments..."

    # --- Rust (nightly via rustup) ---
    if ! command_exists rustc; then
        log "Installing Rust (nightly) via rustup..."
        curl https://sh.rustup.rs -sSf | sh -s -- -y --default-toolchain nightly
        source "$HOME/.cargo/env"
    else
        log "Rust already installed, switching to nightly..."
        rustup install nightly
        rustup default nightly
    fi

    install_pacman \
        dotnet-sdk-8.0 \
        dotnet-sdk \
        dotnet-runtime-8.0 \
        dotnet-runtime

    install_pacman \
        python \
        python-pip \
        go \
        gcc \
        clang \
        make \
        cmake
}

install_tools() {
    log "Installing tools..."

    install_pacman \
        git \
        p7zip \
        wireshark-qt \
        docker \
        audacity \
        curl \
        unzip \
        tar \
        docker-compose \
        steam

    install_yay \
        postman-bin \
        btop
}

install_fonts() {
    log "Installing JetBrains Mono Nerd Font..."

    install_yay ttf-jetbrains-mono-nerd

    log "Refreshing font cache..."
    fc-cache -fv >/dev/null
}

install_apps() {
    log "Installing apps..."

    install_yay \
        spotify \
        discord
}

setup_docker() {
    log "Configuring Docker..."

    sudo systemctl enable docker
    sudo systemctl start docker

    if ! groups "$USER" | grep -q docker; then
        sudo usermod -aG docker "$USER"
    fi
}

setup_github() {
    if [ -z "$1" ] || [ -z "$2" ]; then
        echo "Usage: setup_github <name> <email>"
        return 1
    fi

    git config --global user.name "$1"
    git config --global user.mail "$2"
    git config --global init.defaultBranch main

    mkdir -p "$HOME/.ssh/"
    touch "$HOME/.ssh/config"

    cp "${DRIVE_PATH_KEYS}/github" "$HOME/.ssh/"

    ssh-agent -c | source
    ssh-add "$HOME/.ssh/github"

    chmod 700 "$HOME/.ssh"
    chmod 600 "$HOME/.ssh/github"
    chmod 600 "$HOME/.ssh/config"

    grep -q "Host github.com" "$HOME/.ssh/config" || cat <<EOF >> "$HOME/.ssh/config"
Host github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/github
EOF
}

main() {

    update_system
    install_yay_helper

    install_languages
    install_tools
    install_fonts
    install_apps

    setup_github
    setup_docker

    log "Setup complete!"
}

main
