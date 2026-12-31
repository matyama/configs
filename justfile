# Arch Linux setup and updates
#
# Fresh system:
#   sudo pacman -Syu --needed git just
#   git clone https://github.com/matyama/configs ~/.local/dev/configs
#   cd ~/.local/dev/configs && just install
#
# Notes:
#  - Recipes can be run repeatedly: finished steps are skipped or have no effect
#  - Recipes ask before installing packages. To run them unattended use
#    `just pacman_flags=--noconfirm paru_flags='--noconfirm --skipreview' ...`
#  - See the end of this file for tools that are intentionally not installed

set shell := ["bash", "-euo", "pipefail", "-c"]
set script-interpreter := ["bash", "-euo", "pipefail"]

# Extra flags for `pacman` (and `makepkg` when building paru), e.g. --noconfirm
pacman_flags := ""

# Extra flags for `paru`
paru_flags := ""

pacman := "sudo pacman -S --needed " + pacman_flags

# PKGBUILDs of Rust packages expect build artifacts under the default ./target
paru := "env -u CARGO_TARGET_DIR paru -S --needed " + paru_flags

# Resolve symlinks, so that `links` works even if this file is linked elsewhere
cfg_dir := parent_directory(canonicalize(justfile()))

user := `id -un`

# System files
loader_dir := "/boot/loader"
mkinitcpio_conf := "/etc/mkinitcpio.conf"
nm_dir := "/etc/NetworkManager"
system_bashrc := "/etc/bash.bashrc"
system_bash_logout := "/etc/bash.bash.logout"

# The environment is normally set by `.config/environment.d/00-default.conf`.
# However, that only applies after `just links` and a new session login, so make
# sure that it's defined for the initial installation too.

# XDG: https://wiki.archlinux.org/title/XDG_Base_Directory
export XDG_CACHE_HOME := env('XDG_CACHE_HOME', home_directory() / ".cache")
export XDG_CONFIG_HOME := env('XDG_CONFIG_HOME', home_directory() / ".config")
export XDG_DATA_HOME := env('XDG_DATA_HOME', home_directory() / ".local/share")
export XDG_STATE_HOME := env('XDG_STATE_HOME', home_directory() / ".local/state")

# Extended XDG Base Directory Specification
export XDG_BIN_HOME := env('XDG_BIN_HOME', home_directory() / ".local/bin")
export XDG_DEV_HOME := env('XDG_DEV_HOME', home_directory() / ".local/dev")
export XDG_TMP_HOME := env('XDG_TMP_HOME', XDG_CACHE_HOME / "tmp")

# Rust
export RUSTUP_HOME := env('RUSTUP_HOME', XDG_DATA_HOME / "rustup")
export CARGO_HOME := env('CARGO_HOME', XDG_DATA_HOME / "cargo")
export CARGO_TARGET_DIR := env('CARGO_TARGET_DIR', XDG_CACHE_HOME / "cargo-target")

# Haskell
export GHCUP_USE_XDG_DIRS := env('GHCUP_USE_XDG_DIRS', "1")
export STACK_XDG := env('STACK_XDG', "1")

# Docker, k8s, minikube, krew
export DOCKER_CONFIG := env('DOCKER_CONFIG', XDG_CONFIG_HOME / "docker")
export KUBECONFIG := env('KUBECONFIG', XDG_CONFIG_HOME / "kube")
export KUBECACHEDIR := env('KUBECACHEDIR', XDG_CACHE_HOME / "kube")
export MINIKUBE_HOME := env('MINIKUBE_HOME', XDG_DATA_HOME / "minikube")
export KREW_ROOT := env('KREW_ROOT', XDG_DATA_HOME / "krew")

export PATH := XDG_BIN_HOME + ":" + CARGO_HOME / "bin" + ":" + KREW_ROOT / "bin" + ":" + env('PATH')

git_template_dir := XDG_DATA_HOME / "git-core/templates"
themes_dir := XDG_DATA_HOME / "themes"
icons_dir := XDG_DATA_HOME / "icons"

# List available recipes
[private]
default:
    @{{ quote(just_executable()) }} --justfile {{ quote(justfile()) }} --list --unsorted

# Main #########################################################################

# Notes:
#  - `network` goes last, because switching the backend can drop the connection
#  - Opt-in recipes that are not included: hardware, rust-extra

# Install and configure everything (initial setup)
[group('main')]
install: update-system packages links _languages _aur _desktop _services k8s boot plymouth network
    @echo ">>> Done, reboot for all the changes to take effect"

_languages: rust rust-tools python-tools python-lsp-server haskell

_aur: paru aur-tools tinty

_desktop: bash fish fonts nvim newsboat themes gnome

_services: docker bluetooth mpd sysstat perf resolvconf

# Update the system and all installed tools
[group('main')]
update: update-system update-aur update-rust rust-tools update-python update-tinty update-krew update-nvim

# Notes:
#  - WARN: existing files will be overwritten!
#  - git-core/templates is created because the linked git config references it and
#    git issues a warning if it does not exist

# Link configs and scripts from this repository to HOME (overwrites files!)
[group('main')]
[script]
links: _dirs
    echo ">>> Linking configs from '{{ cfg_dir }}'"
    cd {{ quote(cfg_dir) }}
    find .config .local/share .local/bin -type f -print0 |
        while IFS= read -r -d '' cfg; do
            mkdir -p "$HOME/$(dirname "$cfg")"
            ln -svf "$PWD/$cfg" "$HOME/$cfg"
        done
    echo ">>> Refreshing systemd user environment (note: requires session restart)"
    systemctl --user daemon-reload

# Don't pollute HOME with dot files: applications should either respect XDG
# specification or be configured to do so.

# Remove dot files that are disallowed in HOME's root
[confirm("Remove .bashrc, .bash_history, .bash_logout and .lesshst from HOME (y/N)?")]
[group('main')]
clean:
    @echo ">>> Purging dot files that are disallowed in HOME's root"
    rm -f ~/.bashrc ~/.bash_history ~/.bash_logout ~/.lesshst

# Create directories that applications expect, but don't create on their own
_dirs:
    @mkdir -p \
        "$CARGO_HOME" \
        "$XDG_BIN_HOME" \
        "$XDG_DEV_HOME" \
        "$XDG_TMP_HOME" \
        "$XDG_CACHE_HOME"/newsboat/{articles,podcasts} \
        "$XDG_CACHE_HOME/python" \
        "$XDG_CONFIG_HOME/mpd/playlists" \
        "$XDG_DATA_HOME/fish/vendor_completions.d" \
        "$XDG_DATA_HOME/newsboat" \
        "$XDG_DATA_HOME/python" \
        "$XDG_STATE_HOME"/{bash,mpd,wget} \
        {{ quote(git_template_dir) }}

# Update #######################################################################

# Upgrade system packages
[group('update')]
update-system:
    @echo ">>> Upgrading system packages..."
    sudo pacman -Syu {{ pacman_flags }}

# Upgrade AUR packages
[group('update')]
update-aur:
    @echo ">>> Updating AUR packages..."
    env -u CARGO_TARGET_DIR paru -Sua {{ paru_flags }}

# Update all installed Rust toolchains
[group('update')]
update-rust:
    @echo ">>> Updating Rust toolchains..."
    rustup update

# Upgrade tools installed with uv
[group('update')]
update-python:
    @echo ">>> Updating Python tools..."
    uv tool upgrade --compile-bytecode --all

# TODO: check if the tinted-fzf patch is still necessary

# Update tinted themes
[group('update')]
[script]
update-tinty:
    echo ">>> Updating tinted themes..."
    tinted_fzf="$XDG_DATA_HOME/tinted-theming/tinty/repos/tinted-fzf"
    # drop the local patch below, otherwise tinty won't update the repository
    if [ -d "$tinted_fzf" ]; then
        git -C "$tinted_fzf" reset --hard
    fi
    tinty sync
    chmod +x "$tinted_fzf/ansi/ansi.sh"

# Upgrade kubectl plugins
[group('update')]
update-krew:
    @echo ">>> Updating krew plugins..."
    kubectl krew upgrade

# Update neovim plugins
[group('update')]
update-nvim:
    @echo ">>> Updating neovim plugins..."
    nvim --headless "+Lazy! sync" +qa

# Packages #####################################################################

# Resources:
#  - https://wiki.archlinux.org/title/Network_tools
#
# TODO: replace pacman installs with meta packages (see base-devel)
# TODO: check if relevant & install
#  - cpu-checker: tools to help evaluate certain CPU (or BIOS) features
#    (e.g., kvm-ok)
#
# Installed as dependencies of other packages (`pacman -Sii <pkg>`)
#  - ca-certificates

# Install all (non-optional) packages from the official repositories
[group('packages')]
packages: base cli-tools dev-tools network-tools media-tools gui-apps

# Installed packages:
#  - base-devel: autoconf, automake, binutils, gcc, make, grep, gzip, etc.
#  - fuse2: Filesystem in Userspace
#    (https://github.com/AppImage/AppImageKit/wiki/FUSE)
#  - fwupd: Simple daemon to allow session software to update firmware
#    (https://wiki.archlinux.org/title/Fwupd)
#  - man-db: A utility for reading man pages
#  - openssl: secure sockets layer toolkit (note: includes debian's libssl-dev)
#  - pacman-contrib: scripts and tools for pacman
#    (e.g., https://wiki.archlinux.org/title/Pacman#Pactree)

# Install essential system packages
[group('packages')]
base:
    @echo ">>> Installing essential packages..."
    {{ pacman }} \
        base-devel \
        fuse2 \
        fwupd \
        git \
        just \
        man-db \
        neovim \
        openssl \
        pacman-contrib

# Installed packages:
#  - bat: A cat(1) clone with wings
#  - bat-extras: Bash scripts that integrate bat with various tools
#  - btop: command line resource monitor that shows usage and stats
#  - caligula: A user-friendly, lightweight TUI for disk imaging
#  - chafa: Image visualization for terminal (https://hpjansson.org/chafa/)
#  - direnv: Load environment variables depending on the current directory
#  - dust: A more intuitive version of du in rust
#  - eza: A modern, maintained replacement for 'ls'
#  - fastfetch: A command-line system information tool
#  - fd: Simple, fast and user-friendly alternative to find
#  - fzf: A command-line fuzzy finder (https://github.com/junegunn/fzf)
#    - Implicitly used by: forgit, zoxide (interactive mode)
#  - git-delta: A syntax-highlighting pager for git, diff, and grep output
#  - hexyl: A command-line hex viewer
#  - hyperfine: A command-line benchmarking tool
#  - jq: Command-line JSON processor
#  - lesspipe: an input filter for the pager less
#    (https://github.com/wofr06/lesspipe)
#  - mcfly: Fly through your shell history
#  - newsboat: RSS/Atom feed reader for text terminals
#  - onefetch: Command-line Git information tool
#  - procs: A modern replacement for ps written in Rust
#  - rclone: rsync for cloud storage
#  - ripgrep: Recursively searches directories for a regex pattern
#  - rucola: Terminal-based markdown note manager
#  - sd: Intuitive find & replace CLI (sed alternative)
#  - skim: Fuzzy Finder in rust!
#  - starship: The cross-shell prompt for astronauts
#  - tealdeer: A very fast implementation of tldr in Rust
#  - watchexec: Executes commands in response to file modifications
#    - Replaces cargo-watch (archived)
#    - TODO: try also https://dystroy.org/bacon
#  - wl-clipboard: Command-line copy/paste utilities for Wayland
#  - zoxide: A smarter cd command
#
# XXX: are these really needed?
#  - htop ...btop exists
#  - skim ...fzf exists
#    - TODO: if kept, then set up fish keybindings
#  - wl-clipboard ..."Optional For    : fish  neovim"

# Install command line tools
[group('packages')]
cli-tools:
    @echo ">>> Installing command line tools..."
    {{ pacman }} \
        ascii \
        bash-completion \
        bat \
        bat-extras \
        btop \
        caligula \
        chafa \
        direnv \
        dust \
        eza \
        fastfetch \
        fd \
        fzf \
        git-delta \
        github-cli \
        hexyl \
        htop \
        hyperfine \
        iotop \
        jq \
        lesspipe \
        mcfly \
        moreutils \
        newsboat \
        onefetch \
        procs \
        rclone \
        ripgrep \
        rucola \
        sd \
        skim \
        starship \
        tealdeer \
        tmux \
        tree \
        watchexec \
        wl-clipboard \
        zoxide

# Installed packages:
#  - aws-vault: Securely store and access AWS credentials
#    (https://github.com/99designs/aws-vault)
#  - bash-language-server: language server for Bash
#  - cmake: software build system for C/C++
#  - dockerfile-language-server: language server for Dockerfiles
#  - go: Core compiler tools for the Go programming language
#  - gopls: Language server for Go programming language
#  - just-lsp: language server for just (https://github.com/terror/just-lsp)
#  - linux-tools-meta: Linux kernel tools meta package (e.g., perf)
#  - luajit: Just-In-Time Compiler for Lua (https://luajit.org)
#  - mdbook: Build a book from Markdown files
#    (https://github.com/rust-lang/mdBook)
#  - rustup: The Rust toolchain installer
#  - samply: Command-line sampling profiler for macOS, Linux, and Windows
#  - shellcheck: static analysis tool for shell scripts
#  - shfmt: Formatter for shell programs
#    - used by prettybat from bat-extras
#  - stylua: A Lua code formatter
#  - sysstat: System performance tools for Linux
#    (https://github.com/sysstat/sysstat)
#  - tombi: TOML linter, formatter, and LSP
#  - uv: Python package installer & resolver
#  - yaml-language-server: language server for YAML
#  - yamlfmt: An extensible command line tool or library to format yaml files

# Install development tools and language servers
[group('packages')]
dev-tools:
    @echo ">>> Installing development tools..."
    {{ pacman }} \
        aws-cli-v2 \
        aws-vault \
        bash-language-server \
        cmake \
        docker \
        docker-compose \
        dockerfile-language-server \
        go \
        gopls \
        just-lsp \
        linux-tools-meta \
        lua-language-server \
        luajit \
        mdbook \
        rustup \
        samply \
        shellcheck \
        shfmt \
        stylua \
        sysstat \
        tombi \
        uv \
        yaml-language-server \
        yamlfmt

# Installed packages:
#  - bluetui: TUI for managing bluetooth on Linux
#  - gping: Ping, but with a graph
#  - impala: TUI for managing wifi (uses iwd)
#  - nmap: Utility for network discovery and security auditing
#    (note: includes ncat)
#  - socat: Multipurpose relay (bidirectional data transfer)
#  - traceroute: Tracks the route taken by packets over an IP network
#  - wget: Network utility to retrieve files from the web
#  - whois: Intelligent WHOIS client
#  - xh: Friendly and fast tool for sending HTTP requests
#
# XXX: are these really needed?
#  - blueman ...bluetui exists

# Install network and bluetooth tools
[group('packages')]
network-tools:
    @echo ">>> Installing network tools..."
    {{ pacman }} \
        blueman \
        bluetui \
        bluez \
        bluez-utils \
        gping \
        iftop \
        impala \
        iwd \
        networkmanager \
        nmap \
        socat \
        traceroute \
        wget \
        whois \
        xh

# Installed packages:
#  - cava: Console-based Audio Visualizer with support for multiple backends
#  - mpd: Music Player Daemon
#  - mpv: command line video player
#  - rmpc: A modern, configurable, terminal based MPD client

# Install audio and video tools
[group('packages')]
media-tools:
    @echo ">>> Installing media tools..."
    {{ pacman }} \
        cava \
        mpd \
        mpv \
        rmpc

# Installed packages:
#  - gimp: GNU Image Manipulation Program
#  - inkscape: vector graphics editor

# Install graphical applications
[group('packages')]
gui-apps:
    @echo ">>> Installing graphical applications..."
    {{ pacman }} \
        alacritty \
        firefox \
        gimp \
        gnome-tweaks \
        inkscape

# Installed packages:
#  - alsa-firmware, sof-firmware: firmware for (Intel) sound cards
#  - alsa-utils: ALSA command line tools (e.g., alsamixer)
#  - intel-gpu-tools: tools for Intel graphics (e.g., intel_gpu_top)
#  - intel-media-driver, libva-intel-driver: hardware video acceleration
#    (https://wiki.archlinux.org/title/Hardware_video_acceleration)
#  - intel-ucode: https://wiki.archlinux.org/title/Microcode
#  - power-profiles-daemon: power profiles, started on demand by GNOME
#  - smartmontools: S.M.A.R.T. monitoring of storage devices (e.g., smartctl)
#  - vulkan-intel: Vulkan driver for Intel graphics

# Install packages specific to an Intel laptop (optional)
[group('packages')]
hardware:
    @echo ">>> Installing hardware specific packages..."
    {{ pacman }} \
        alsa-firmware \
        alsa-utils \
        intel-gpu-tools \
        intel-media-driver \
        intel-ucode \
        libva-intel-driver \
        power-profiles-daemon \
        smartmontools \
        sof-firmware \
        vulkan-intel

# AUR ##########################################################################

# Install paru, an AUR helper and pacman wrapper
[group('aur')]
[script]
paru: base rust
    if command -v paru >/dev/null; then
        echo ">>> $(paru --version) already installed"
        exit
    fi
    echo ">>> Installing paru: https://github.com/Morganamilo/paru"
    repo="$XDG_DEV_HOME/paru"
    if [ -d "$repo" ]; then
        git -C "$repo" pull --ff-only
    else
        git clone https://aur.archlinux.org/paru "$repo"
    fi
    env -u CARGO_TARGET_DIR \
        makepkg --dir "$repo" --syncdeps --install --needed {{ pacman_flags }}

# Packages distributing pre-built binaries:
#  - grpcurl: Like cURL, but for gRPC
#  - hadolint: Dockerfile linter
#
# Other packages:
#  - forgit: Utility tool for using git interactively

# Install tools from AUR
[group('aur')]
aur-tools: paru
    @echo ">>> Installing AUR packages..."
    {{ paru }} grpcurl-bin hadolint-bin
    {{ paru }} --noprovides forgit

# Notes:
#  - Requires linked configs
#  - `tinty init` applies `default-scheme` from the config unless there already is
#    a current scheme (change it with `tinty apply <scheme>`)

# Install tinty, a base16 and base24 color scheme manager
[group('aur')]
tinty: paru links
    @echo ">>> Installing tinty: https://github.com/tinted-theming/tinty"
    {{ paru }} tinty-git
    @echo ">>> Setting up tinted themes..."
    tinty sync
    tinty init

# Languages ####################################################################

# TODO: pin nightly to a corresponding stable revision

# Install the stable Rust toolchain
[group('languages')]
rust:
    @echo ">>> Installing Rust toolchain and components..."
    {{ pacman }} rustup
    rustup toolchain install stable --component rust-src,rust-analyzer
    rustup default >/dev/null 2>&1 || rustup default stable

# Install beta and nightly Rust toolchains (optional)
[group('languages')]
rust-extra: rust
    @echo ">>> Installing beta and nightly Rust toolchains..."
    rustup toolchain install beta --component rust-src,rust-analyzer
    rustup toolchain install nightly --component miri

# Installed tools:
#  - mdbook-katex: Preprocessor for mdBook using KaTeX to render LaTeX math
#    (https://github.com/lzanini/mdbook-katex)
#  - proximity-sort: Simple command-line utility for sorting inputs by
#    proximity to a path argument (https://github.com/jonhoo/proximity-sort)
#  - tokio-console: A debugger for async Rust

# Install or update Rust tools from crates.io
[group('languages')]
rust-tools: rust _dirs
    @echo ">>> Installing Rust tools..."
    cargo install --locked mdbook-katex proximity-sort tokio-console
    tokio-console gen-completion fish \
        >"$XDG_DATA_HOME/fish/vendor_completions.d/tokio-console.fish"

# Installed tools:
#  - ansible, ansible-lint: https://www.ansible.com
#  - gdbgui: https://www.gdbgui.com
#  - maturin: https://www.maturin.rs
#  - pre-commit: https://pre-commit.com
#  - pssh: asynchronous parallel SSH library (https://parallel-ssh.org)
#  - ruff: https://docs.astral.sh/ruff
#  - sqlfluff: https://github.com/sqlfluff/sqlfluff
#  - ty: https://docs.astral.sh/ty
#  - yamllint: https://github.com/adrienverge/yamllint

# Install Python tools
[group('languages')]
python-tools: _uv _dirs
    @echo ">>> Installing Python tools..."
    uv tool install --compile-bytecode \
        --with-executables-from ansible-lint ansible
    for tool in gdbgui maturin pre-commit pssh ruff sqlfluff ty yamllint; do \
        uv tool install --compile-bytecode "$tool"; \
    done
    @echo ">>> Installing pre-commit hooks globally"
    pre-commit init-templatedir {{ quote(git_template_dir) }}

# Additional plugins:
#  - https://github.com/python-lsp/pylsp-mypy
#  - https://github.com/python-lsp/python-lsp-ruff
#  - https://github.com/python-lsp/python-lsp-black
#  - https://github.com/python-rope/pylsp-rope

# Install Python language server with plugins
[group('languages')]
python-lsp-server: _uv
    @echo ">>> Installing python-lsp-server: https://github.com/python-lsp/python-lsp-server"
    uv tool install \
        --compile-bytecode \
        --with pylsp-mypy,python-lsp-black,pylsp-rope \
        --with git+https://github.com/python-lsp/python-lsp-ruff \
        "python-lsp-server[all]"

_uv:
    {{ pacman }} uv

# Haskell toolchain and project builder
#  - [ghcup](https://www.haskell.org/ghcup/)
#  - [stack](https://docs.haskellstack.org/en/stable/README/)
#
# Installed tools:
#  - fourmolu: Haskell source code formatter
#  - hlint: Haskell source code suggestions
#  - hls: Haskell Language Server

# Install Haskell toolchain and tools
[group('languages')]
haskell: ghc cabal hls stack fourmolu hlint

# Install Haskell toolchain installer
[group('languages')]
ghcup: paru
    @echo ">>> Installing Haskell toolchain installer..."
    {{ pacman }} base-devel gmp
    {{ paru }} ghcup-hs-bin
    @echo ">>> Enabling 3rd party tools (fourmolu, hlint, etc.)"
    ghcup config add-release-channel --force 3rdparty

# Pinned to the newest version for which HLS includes its hlint plugin (it bundles
# apply-refact to apply hints; not available for 9.10 and 9.14)
#  - https://haskell-language-server.readthedocs.io/en/latest/support/plugin-support.html

# Install the Glasgow Haskell Compiler
[group('languages')]
ghc version="9.12.4": ghcup
    ghcup install ghc --set {{ quote(version) }}

# Install Cabal
[group('languages')]
cabal: (_ghcup-latest "cabal")

# Install Haskell Language Server
[group('languages')]
hls: (_ghcup-latest "hls")

# Install Haskell Stack
[group('languages')]
stack: (_ghcup-latest "stack")

# Install fourmolu
[group('languages')]
fourmolu: (_ghcup-latest "fourmolu")

# Install hlint
[group('languages')]
hlint: (_ghcup-latest "hlint")

# note: without --set only versioned binaries (e.g., hlint-x.y) of 3rd party tools
# end up on the PATH
_ghcup-latest tool: ghcup
    ghcup install {{ tool }} --set latest

# Shell & desktop ##############################################################

# Notes:
#  - The default location (HOME) for user's files is compiled in, so the only
#    option how to change it is this hack using system-wide configs
#  - Check man bash for supported files (SYSTEM_BASHRC, SYSTEM_BASH_LOGOUT)

# Load bash configs from XDG_CONFIG_HOME
[group('shell & desktop')]
[script]
bash: links
    if ! grep -qs USER_BASHRC_RUN {{ quote(system_bashrc) }}; then
        echo ">>> Adding custom bashrc loading to '{{ system_bashrc }}'"
        sudo tee -a {{ quote(system_bashrc) }} >/dev/null <<'EOF'

    # Load bashrc from user's custom location instead of ~/.bashrc
    if [ -s "${XDG_CONFIG_HOME:-$HOME/.config}/bash/bashrc" ] && [ "${USER_BASHRC_RUN:-no}" != yes ]; then
        . "${XDG_CONFIG_HOME:-$HOME/.config}/bash/bashrc"
    fi
    EOF
    fi
    if ! grep -qsi "load bash_logout" {{ quote(system_bash_logout) }}; then
        echo ">>> Adding custom bash_logout loading to '{{ system_bash_logout }}'"
        sudo tee -a {{ quote(system_bash_logout) }} >/dev/null <<'EOF'

    # Load bash_logout from user's custom location instead of ~/.bash_logout
    if [ -s "${XDG_CONFIG_HOME:-$HOME/.config}/bash/bash_logout" ]; then
        . "${XDG_CONFIG_HOME:-$HOME/.config}/bash/bash_logout"
    fi
    EOF
    fi

# Install fish and make it the login shell
[group('shell & desktop')]
[script]
fish:
    {{ pacman }} fish
    if [ "$(getent passwd {{ user }} | cut -d: -f7)" != /usr/bin/fish ]; then
        echo ">>> Changing login shell of '{{ user }}' to fish (requires new login)"
        sudo chsh -s /usr/bin/fish {{ user }}
    fi

# Installed packages:
#  - ttf-meslo-nerd: Patched font Meslo LG from nerd fonts library

# Install fonts and reload fonts cache
[group('shell & desktop')]
fonts:
    @echo ">>> Installing fonts..."
    {{ pacman }} fontconfig noto-fonts ttf-meslo-nerd
    fc-cache -f

# Set up neovim spell-check
[group('shell & desktop')]
nvim:
    @echo ">>> Setting up neovim spell-check"
    mkdir -p "$XDG_CONFIG_HOME/nvim/spell"
    touch "$XDG_CONFIG_HOME/nvim/spell/en.utf-8.add"

# Newsboat needs pre-existing config directory to pick it up instead of HOME:
# https://github.com/newsboat/newsboat/issues/2658#issuecomment-1886815612

# Set up newsboat (note: edit 'urls' manually)
[group('shell & desktop')]
newsboat: _dirs
    @echo ">>> Configuring newsboat (note: edit 'urls' manually)"
    mkdir -p "$XDG_CONFIG_HOME/newsboat"
    touch "$XDG_CONFIG_HOME/newsboat/urls"
    chmod u=rw,g=r,o= "$XDG_CONFIG_HOME/newsboat/urls"

# Resources:
#  - https://github.com/Fausto-Korpsvart/Gruvbox-GTK-Theme#cli-installation
#  - Installed artifacts:
#   - Installs themes to `$XDG_DATA_HOME/themes`
#   - Links assets to `$XDG_CONFIG_HOME/gtk-4.0` if `--libadwaita` is specified
#   - Links icons to `$XDG_DATA_HOME/icons`
#  - Uninstall themes with `./install.sh --uninstall`, manually remove icons
#
# Notes:
#  - Most of the icons are symlinks, but the linked git config disables them
#  - The installation script modifies a tracked file, which can block updates

# Install Gruvbox GTK theme and icons
[group('shell & desktop')]
[script]
themes:
    {{ pacman }} sassc
    repo="$XDG_DATA_HOME/gruvbox-gtk-theme"
    if [ -d "$repo" ]; then
        echo ">>> Updating GTK theme repository in '$repo'"
        git -C "$repo" checkout -- themes/src/sass/_tweaks-temp.scss
        git -C "$repo" pull --ff-only
    else
        echo ">>> Cloning GTK theme repository to '$repo'"
        git clone --depth 1 --config core.symlinks=true \
            https://github.com/Fausto-Korpsvart/Gruvbox-GTK-Theme "$repo"
    fi
    echo ">>> Installing Gruvbox GTK theme..."
    mkdir -p {{ quote(themes_dir) }} {{ quote(icons_dir) }}
    "$repo/themes/install.sh" \
        --dest {{ quote(themes_dir) }} \
        --theme grey \
        --libadwaita \
        --tweaks outline
    echo ">>> Linking Gruvbox icons..."
    ln -svfnt {{ quote(icons_dir) }} "$repo"/icons/Gruvbox-{Dark,Light}

# Note: GNOME itself is expected to be installed already (e.g., by archinstall)
#
# Resources:
#  - https://wiki.archlinux.org/title/GNOME
#  - https://wiki.archlinux.org/title/GNOME/Files
#  - List current settings: `gsettings list-recursively org.gnome.nautilus`
#
# XXX: load in bulk from an .ini file (persisted in this repo)
#  - dconf dump /org/gnome/nautilus/ > nautilus.ini
#  - dconf load /org/gnome/nautilus/ < nautilus.ini
#  - possible issue: dconf ignores schema, so it's blind to defaults

# Configure GNOME desktop and its applications
[group('shell & desktop')]
gnome: _gnome-calculator _gnome-calendar _gnome-desktop _gnome-nautilus _gnome-bookmarks

[script]
_gnome-calculator:
    if ! gsettings list-keys org.gnome.calculator >/dev/null 2>&1; then
        echo ">>> Skipping GNOME calculator: not installed"
        exit
    fi
    echo ">>> Configuring GNOME calculator"
    gsettings set org.gnome.calculator accuracy 9
    gsettings set org.gnome.calculator angle-units 'radians'
    gsettings set org.gnome.calculator base 10
    gsettings set org.gnome.calculator button-mode 'advanced'
    gsettings set org.gnome.calculator number-format 'automatic'

[script]
_gnome-calendar:
    if ! gsettings list-keys org.gnome.calendar >/dev/null 2>&1; then
        echo ">>> Skipping GNOME calendar: not installed"
        exit
    fi
    echo ">>> Configuring GNOME calendar"
    gsettings set org.gnome.calendar active-view 'week'
    gsettings set org.gnome.calendar weather-settings "(false, false, '', @mv nothing)"
    gsettings set org.gnome.calendar week-view-zoom-level 1.0
    gsettings set org.gnome.calendar window-maximized true

_gnome-desktop:
    @echo ">>> Configuring GNOME desktop"
    @gsettings set org.gnome.desktop.interface clock-format '24h'
    @gsettings set org.gnome.desktop.interface clock-show-date true
    @gsettings set org.gnome.desktop.interface clock-show-seconds true
    @gsettings set org.gnome.desktop.interface clock-show-weekday true
    @gsettings set org.gnome.desktop.interface show-battery-percentage true
    @gsettings set org.gnome.desktop.notifications show-in-lock-screen false
    @gsettings set org.gnome.desktop.privacy old-files-age 2
    @gsettings set org.gnome.desktop.privacy remove-old-temp-files true
    @gsettings set org.gnome.desktop.privacy remove-old-trash-files true
    @gsettings set org.gnome.desktop.privacy report-technical-problems false
    @gsettings set org.gnome.desktop.privacy send-software-usage-stats false
    @gsettings set org.gnome.system.locale region 'en_GB.UTF-8'
    @gsettings set org.gnome.system.location enabled false

[script]
_gnome-nautilus:
    if ! gsettings list-keys org.gnome.nautilus.preferences >/dev/null 2>&1; then
        echo ">>> Skipping GNOME nautilus: not installed"
        exit
    fi
    echo ">>> Configuring GNOME files (nautilus)"
    gsettings set org.gnome.nautilus.compression default-compression-format 'zip'
    gsettings set org.gnome.nautilus.icon-view default-zoom-level 'small'
    gsettings set org.gnome.nautilus.list-view default-visible-columns \
        "['name', 'size', 'type', 'owner', 'permissions', 'date_modified']"
    gsettings set org.gnome.nautilus.list-view default-zoom-level 'small'
    gsettings set org.gnome.nautilus.list-view use-tree-view false
    gsettings set org.gnome.nautilus.preferences click-policy 'double'
    gsettings set org.gnome.nautilus.preferences date-time-format 'simple'
    gsettings set org.gnome.nautilus.preferences default-folder-viewer 'list-view'
    gsettings set org.gnome.nautilus.preferences default-sort-in-reverse-order false
    gsettings set org.gnome.nautilus.preferences default-sort-order 'name'
    gsettings set org.gnome.nautilus.preferences recursive-search 'local-only'
    gsettings set org.gnome.nautilus.preferences search-filter-time-type 'last_modified'
    gsettings set org.gnome.nautilus.preferences show-delete-permanently false
    gsettings set org.gnome.nautilus.preferences show-directory-item-counts 'local-only'
    gsettings set org.gnome.nautilus.preferences show-image-thumbnails 'never'

[script]
_gnome-bookmarks: _dirs
    bookmarks="$XDG_CONFIG_HOME/gtk-3.0/bookmarks"
    echo ">>> Configuring '$bookmarks'"
    mkdir -p "$(dirname "$bookmarks")"
    for dir in "$XDG_DEV_HOME" "$XDG_TMP_HOME"; do
        grep -qsxF "file://$dir" "$bookmarks" || echo "file://$dir" >>"$bookmarks"
    done

# System #######################################################################

# TODO: https://wiki.archlinux.org/title/Docker#Rootless_Docker_daemon

# Install and enable docker, and add current user to the docker group
[group('system')]
docker:
    {{ pacman }} docker docker-compose
    @echo ">>> Enabling docker..."
    sudo systemctl enable --now docker.service containerd.service
    @echo ">>> Adding '{{ user }}' to the 'docker' group (requires new login)"
    sudo usermod -aG docker {{ user }}

# Enable bluetooth
[group('system')]
bluetooth:
    {{ pacman }} bluez bluez-utils
    @echo ">>> Enabling bluetooth..."
    sudo systemctl enable --now bluetooth.service

# Enable Music Player Daemon (as a user service)
[group('system')]
mpd: links
    {{ pacman }} mpd
    @echo ">>> Enabling mpd..."
    systemctl --user enable --now mpd.service

# Enable collection of system performance statistics
[group('system')]
sysstat:
    {{ pacman }} sysstat
    @echo ">>> Enabling sysstat..."
    sudo systemctl enable --now sysstat.service

# Configure perf to store build-ids outside of HOME
[group('system')]
perf:
    {{ pacman }} perf
    @echo ">>> Configuring perf 'buildid.dir=/var/cache/perf-buildid'"
    sudo perf config --system buildid.dir=/var/cache/perf-buildid

# https://superuser.com/a/1544697

# Provide resolvconf via systemd-resolved
[group('system')]
resolvconf:
    sudo ln -svfn /usr/bin/resolvectl /usr/local/bin/resolvconf

# TODO: I'm a simple man, I like GRUB, so switch to it
#
# Resources:
#  - https://wiki.archlinux.org/title/Kernel_parameters#systemd-boot
#
# Notes:
#  - Files under /boot might be readable only by root
#  - quiet and splash parameters enable the plymouth splash screen

# Configure boot loader and kernel parameters (systemd-boot)
[group('system')]
[script]
boot:
    loader={{ quote(loader_dir) }}
    if ! sudo test -f "$loader/loader.conf"; then
        echo ">>> Skipping boot loader setup: '$loader/loader.conf' not found" >&2
        exit
    fi
    echo ">>> Enabling editing of kernel parameters from the boot menu"
    if sudo grep -qE '^editor\s' "$loader/loader.conf"; then
        sudo sed -i -E 's/^editor\s.*$/editor 1/' "$loader/loader.conf"
    else
        echo 'editor 1' | sudo tee -a "$loader/loader.conf" >/dev/null
    fi
    echo ">>> Adding 'quiet splash' to kernel parameters"
    sudo find "$loader/entries" -name '*.conf' -exec sed -i -E \
        -e '/^options\s/{/\squiet(\s|$)/!s/\s*$/ quiet/}' \
        -e '/^options\s/{/\ssplash(\s|$)/!s/\s*$/ splash/}' \
        {} +

# Resources:
#  - https://wiki.archlinux.org/title/Plymouth#mkinitcpio
#  - https://wiki.archlinux.org/title/Mkinitcpio#Manual_generation

# Set up graphical boot splash screen
[group('system')]
[script]
plymouth:
    {{ pacman }} plymouth
    conf={{ quote(mkinitcpio_conf) }}
    if grep -qE '^HOOKS=.*\bplymouth\b' "$conf"; then
        echo ">>> The plymouth hook is already set in '$conf'"
    elif grep -qE '^HOOKS=.*\bencrypt\b' "$conf"; then
        echo ">>> Adding the plymouth hook to '$conf'"
        # must be placed before the hook asking for a password
        sudo sed -i.bak -E '/^HOOKS=/s/\b(sd-)?encrypt\b/plymouth &/' "$conf"
        echo ">>> Re-generating initramfs images"
        if ! sudo mkinitcpio --allpresets; then
            echo ">>> Failed! Restoring '$conf', fix the issue and try again" >&2
            sudo mv "$conf.bak" "$conf"
            exit 1
        fi
        sudo rm "$conf.bak"
    else
        echo ">>> No encrypt hook in '$conf', add the plymouth hook manually" >&2
    fi

# Resources:
#  - https://wiki.archlinux.org/title/NetworkManager#Using_iwd_as_the_Wi-Fi_backend
#
# Notes:
#  - wpa_supplicant must be disabled to make networkmanager work with iwd

# Enable NetworkManager with iwd backend (can drop the current connection!)
[group('system')]
[script]
network:
    {{ pacman }} networkmanager iwd
    echo ">>> Enabling NetworkManager with iwd backend..."
    changed=no
    if ! sudo grep -rqsE '^\s*wifi\.backend\s*=\s*iwd' {{ quote(nm_dir) }}; then
        sudo mkdir -p {{ quote(nm_dir / "conf.d") }}
        printf '%s\n' '[device]' 'wifi.backend=iwd' 'wifi.iwd.autoconnect=yes' |
            sudo tee {{ quote(nm_dir / "conf.d/wifi_backend.conf") }} >/dev/null
        changed=yes
    fi
    sudo systemctl disable --now wpa_supplicant.service
    sudo systemctl enable --now NetworkManager.service
    if [ "$changed" = yes ]; then
        sudo systemctl restart NetworkManager.service
    fi

# Kubernetes ###################################################################

# Resources:
#  - [k8s tools](https://kubernetes.io/docs/tasks/tools)
#  - [Minikube](https://minikube.sigs.k8s.io/docs)
#  - [Helm docs](https://helm.sh/docs/)
#  - [k8s krew](https://krew.sigs.k8s.io/)
#  - [kubectx](https://github.com/ahmetb/kubectx)
#  - TODO: https://minikube.sigs.k8s.io/docs/tutorials/nvidia

# Install Kubernetes tools
[group('k8s')]
k8s:
    @echo ">>> Installing k8s, drivers, runtime & tools..."
    {{ pacman }} helm krew kubectl minikube
    @echo ">>> Installing krew plugins..."
    kubectl krew install ctx

# Tests ########################################################################

# Test docker installation
[group('test')]
test-docker:
    docker run --rm hello-world

# Test minikube installation (starts and stops a local cluster)
[group('test')]
[script]
test-k8s:
    echo ">>> Starting minikube"
    trap 'echo ">>> Shutting down minikube"; minikube stop' EXIT
    minikube start --cpus 2 --memory 2048 --driver docker
    minikube status
    echo ">>> Current k8s context is '$(kubectl ctx -c)'"
    kubectl cluster-info
    kubectl get nodes

# Misc #########################################################################

# Set appropriate file permissions in ~/.ssh
[group('misc')]
[script]
fix-ssh-perms:
    dir="$HOME/.ssh"
    echo ">>> Setting appropriate file permissions for files in '$dir'"
    chmod 700 "$dir"
    if [ -d "$dir/config.d" ]; then
        chmod 700 "$dir/config.d"
    fi
    find "$dir" -maxdepth 1 -type f \( \
        -name '*.pub' -exec chmod 644 {} + -o \
        -name authorized_keys -exec chmod 644 {} + -o \
        -name '*.pem' -exec chmod 400 {} + -o \
        \( -name 'id_*' -o -name config -o -name 'known_hosts*' \) -exec chmod 600 {} + \
        \)

# Not installed ################################################################

# Tools that the old Makefile or bootstrap.sh installed or mentioned, but which are
# not used on the current system. Kept here in case they're needed again.
#
# Applications:
#  - bitwarden, bitwarden-cli: password manager (https://bitwarden.com)
#  - calibre: ebook manager (https://calibre-ebook.com)
#  - dbeaver: universal database tool (https://dbeaver.io)
#    alternatively: https://github.com/ShayanAbbas1/dbdelve
#  - gparted: partition editor
#  - keybase: https://wiki.archlinux.org/title/Keybase
#  - mypaint: painting application
#  - slack, zoom
#  - zathura: document viewer (https://pwmt.org/projects/zathura)
#
# Desktop:
#  - gnome: the whole package group (expected to be installed by archinstall)
#  - gnome-themes-extra: optional for Gruvbox-GTK-Theme
#
# Virtualization:
#  - kvm: qemu, libvirt, virt-manager, bridge-utils and the kvm2 minikube driver
#
# System and command line tools:
#  - adb (android-tools): https://developer.android.com/tools/adb
#  - clickhouse: https://clickhouse.com/docs/en/integrations/sql-clients/cli
#  - dos2unix: line endings converter
#  - entr: Run arbitrary commands when files change (see watchexec)
#  - git-lfs: Git extension for versioning large files (https://git-lfs.com)
#    (note: the git config does define its filters)
#  - kcat: Generic command line non-JVM Apache Kafka producer and consumer
#  - pandoc: universal document converter
#  - perl-image-exiftool: read and write meta information in multimedia files
#  - redis: Redis command line client and other tools
#  - snap
#  - tesseract, tesseract-data-eng: Tesseract Open Source OCR Engine
#  - tlp: power management (see power-profiles-daemon)
#  - tshark (wireshark-cli): Terminal version of wireshark
#  - wireguard-tools: fast, modern, secure VPN tunnel
#
# Development tools and libraries:
#  - capnproto: Cap'N Proto compiler tools (https://capnproto.org)
#  - coz: Causal Profiling (https://github.com/plasma-umass/coz)
#  - glpk: GLPK toolkit (https://www.gnu.org/software/glpk/)
#  - heaptrack: A heap memory profiler for Linux
#  - jdk-openjdk: Java Development Kit
#  - lld: LLD is a new, high-performance linker
#  - lldb: High-performance debugger (https://lldb.llvm.org)
#  - musl: tools for cross-compilation to musl target
#  - nvm, npm: Node Version Manager and Node.js package manager
#  - python3.6 to python3.11: use `uv python install` instead
#  - typescript, typescript-language-server: https://www.typescriptlang.org
#  - valgrind: memory debugger and profiler
#
# Rust tools (crates):
#  - bitcli: Simple CLI tool for URL shortening via Bitly
#  - click: Command Line Interactive Controller for Kubernetes (unmaintained,
#    replace with k9s)
#  - cross: "Zero setup" cross compilation and "cross testing" of Rust crates
#  - junitify: takes JSON tests from stdin and writes JUnit XML
#  - sqlx-cli: https://crates.io/crates/sqlx-cli
#  - cargo-* subcommands: audit, auditable, bloat, check-external-types, criterion,
#    deb, deny, depgraph, duplicates, expand, hack, insta, llvm-cov, llvm-lines,
#    machete, msrv, nextest, outdated, readme, semver-checks, show-asm, sort,
#    tarpaulin, udeps, vet, workspaces
#
# Installed only as dependencies of other packages:
#  - ffmpeg, graphviz, lz4, nodejs, protobuf, sqlite, zstd
