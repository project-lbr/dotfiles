#!/bin/bash

# --- Colors ---
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

die() {
  echo -e "${RED}Error: $1${NC}" >&2
  exit 1
}

# Protection against running as root/sudo
if [ "$EUID" -eq 0 ]; then
  echo -e "${RED}Error: Do not run this script as sudo or root!${NC}"
  echo "The script will ask for root (sudo) privileges itself when it needs them."
  exit 1
fi

# CachyOS detection (this script is for CachyOS only)
IS_CACHYOS=false
if [ -f /etc/os-release ]; then
  . /etc/os-release
  if [ "$ID" = "cachyos" ] || grep -qi "cachyos" /etc/os-release; then
    IS_CACHYOS=true
  fi
fi

if [ "$IS_CACHYOS" = false ]; then
  echo -e "${RED}Error: This script is intended for CachyOS only!${NC}"
  echo "On Arch Linux or EndeavourOS, use install_apps.sh instead."
  exit 1
fi

echo -e "${BLUE}Starting application installation on CachyOS...${NC}"

# --- PACKAGE LIST (Optimized for CachyOS) ---
PKGS=(
  # Internet & Communication (Zen and Helium come from the CachyOS repo)
  "zen-browser-bin" "helium-browser-bin" "discord" "thunderbird" "tailscale"
  "filezilla" "bitwarden" "obsidian"

  # Media & Office
  "vlc" "obs-studio" "freecad"
  "audacity"

  # Editors & Development
  "neovim" "micro" "git" "git-delta" "lazygit" "antigravity"

  # Terminal & Shell
  "kitty" "fish" "starship" "fastfetch" "btop" "yazi" "bat" "fzf"
  "zoxide" "tealdeer" "curl" "fd" "ncdu" "eza" "tmux" "isd"

  # Needed by the dotfiles (kitty font, yazi and tmux clipboard, LazyVim search)
  "ttf-jetbrains-mono-nerd" "wl-clipboard" "ripgrep"

  # System Tools (CachyOS uses the native Btrfs Assistant instead of Timeshift)
  "btrfs-assistant" "flameshot" "stow" "syncthing" "openssh"
)

# Packages from the AUR
AUR_PKGS=(
  "localsend-bin" "stoat-desktop-bin" "spotify" "droidcam"
  "visual-studio-code-bin" "sesh-bin"
  "wordcraft-bin" "gridcraft-bin" "deckcraft-bin" "pdfcraft-bin"
)

# Add the Seafoam Labs repository (https://repo.seafoam-labs.org/setup), the source of Shelly.
# It goes before the CachyOS repos, which ship their own conflicting build of Shelly.
PACMAN_CONF="/etc/pacman.conf"
SEAFOAM_KEY="BB62CD2725FD8E25558F900A84F94F672976872C"
if ! grep -q '^\[seafoam-labs\]' "$PACMAN_CONF"; then
  echo -e "${BLUE}Adding the seafoam-labs repository...${NC}"
  sudo pacman-key --recv-keys "$SEAFOAM_KEY" --keyserver hkps://keyserver.ubuntu.com &&
    sudo pacman-key --lsign-key "$SEAFOAM_KEY" ||
    die "Could not import the Seafoam Labs signing key."
  FIRST_REPO="$(awk '/^\[/ && !/^\[options\]/ { print NR; exit }' "$PACMAN_CONF")"
  [ -n "$FIRST_REPO" ] || die "Could not add the seafoam-labs repository."
  sudo cp "$PACMAN_CONF" "$PACMAN_CONF.bak" &&
    sudo sed -i "${FIRST_REPO}i [seafoam-labs]\nSigLevel = Required DatabaseOptional\nServer = https://mirrors.seafoam-labs.org/seafoam-labs/\$arch\n" "$PACMAN_CONF" ||
    die "Could not add the seafoam-labs repository."
fi

echo -e "${BLUE}Updating system...${NC}"
sudo pacman -Syu --noconfirm || die "System update failed."

# Shelly CLI, its terminal UI and Flatpak support.
# --ask 4 lets pacman replace the conflicting shelly package from CachyOS.
if ! pacman -Q shelly-cli shelly-tui shelly-flatpak-backend &>/dev/null; then
  echo -e "${BLUE}Installing Shelly...${NC}"
  sudo pacman -S --noconfirm --ask 4 seafoam-labs/shelly-cli seafoam-labs/shelly-tui \
    seafoam-labs/shelly-flatpak-backend || die "Could not install Shelly."
fi

echo -e "${BLUE}Installing repository packages...${NC}"
shelly install standard --needed --no-confirm base-devel "${PKGS[@]}" ||
  die "Some packages were not installed, see the output above."

# Shelly asks to review each PKGBUILD and import PGP keys, so this part is interactive.
# One package at a time, so a failed build does not stop the others.
echo -e "${BLUE}Installing AUR packages (confirm the PKGBUILD reviews)...${NC}"
FAILED=()
for pkg in "${AUR_PKGS[@]}"; do
  shelly install aur --needed "$pkg" || FAILED+=("$pkg")
done
[ "${#FAILED[@]}" -eq 0 ] || die "These AUR packages were not installed: ${FAILED[*]}"

echo -e "${GREEN}Application installation on CachyOS completed!${NC}"
