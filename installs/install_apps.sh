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

# Detection and blocking of CachyOS
if [ -f /etc/os-release ]; then
  . /etc/os-release
  if [ "$ID" = "cachyos" ] || grep -qi "cachyos" /etc/os-release; then
    echo -e "${RED}Error: This script does not support CachyOS, use install_apps_cachyos.sh instead.${NC}"
    exit 1
  fi
fi

echo -e "${BLUE}Starting application installation...${NC}"

# --- 3. PACKAGE LIST (Tuxmate) ---
PKGS=(
  # Internet & Communication
  "discord" "thunderbird" "tailscale"
  "filezilla" "bitwarden" "obsidian"

  # Media & Office
  "vlc" "obs-studio" "freecad"
  "audacity"

  # Editors & Development
  "neovim" "micro" "git" "git-delta" "lazygit"

  # Terminal & Shell
  "kitty" "fish" "starship" "fastfetch" "btop" "yazi" "bat" "fzf"
  "zoxide" "tealdeer" "curl" "fd" "ncdu" "eza" "tmux" "isd"

  # Needed by the dotfiles (kitty font, yazi and tmux clipboard, LazyVim search)
  "ttf-jetbrains-mono-nerd" "wl-clipboard" "ripgrep"

  # System Tools
  "timeshift" "flameshot" "stow" "syncthing" "openssh"
)

# Packages from the AUR
AUR_PKGS=(
  "zen-browser-bin" "helium-browser-bin" "antigravity"
  "localsend-bin" "stoat-desktop-bin" "spotify" "droidcam"
  "visual-studio-code-bin" "sesh-bin"
  "wordcraft-bin" "gridcraft-bin" "deckcraft-bin" "pdfcraft-bin"
)

# Add the Seafoam Labs repository (https://repo.seafoam-labs.org/setup), the source of Shelly
PACMAN_CONF="/etc/pacman.conf"
SEAFOAM_KEY="BB62CD2725FD8E25558F900A84F94F672976872C"
if ! grep -q '^\[seafoam-labs\]' "$PACMAN_CONF"; then
  echo -e "${BLUE}Adding the seafoam-labs repository...${NC}"
  sudo pacman-key --recv-keys "$SEAFOAM_KEY" --keyserver hkps://keyserver.ubuntu.com &&
    sudo pacman-key --lsign-key "$SEAFOAM_KEY" ||
    die "Could not import the Seafoam Labs signing key."
  sudo cp "$PACMAN_CONF" "$PACMAN_CONF.bak" &&
    printf '\n[seafoam-labs]\nSigLevel = Required DatabaseOptional\nServer = https://mirrors.seafoam-labs.org/seafoam-labs/$arch\n' |
    sudo tee -a "$PACMAN_CONF" >/dev/null ||
    die "Could not add the seafoam-labs repository."
fi

echo -e "${BLUE}Updating system...${NC}"
sudo pacman -Syu --noconfirm || die "System update failed."

# Shelly CLI, its terminal UI and Flatpak support
if ! pacman -Q shelly-cli shelly-tui shelly-flatpak-backend &>/dev/null; then
  echo -e "${BLUE}Installing Shelly...${NC}"
  sudo pacman -S --noconfirm seafoam-labs/shelly-cli seafoam-labs/shelly-tui \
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

echo -e "${GREEN}Application installation completed!${NC}"
