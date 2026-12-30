#!/bin/bash

# --- 1. SETTINGS ---
GITHUB_USER="project-lbr"
REPO_NAME="dotfiles"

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

echo -e "${BLUE}Setting up dotfiles and Stow...${NC}"

# --- 2. Preparation (Git and Dotfiles) ---
echo -e "${BLUE}Checking if dotfiles exist...${NC}"

# If git is not installed, install it
if ! command -v git &>/dev/null; then
  echo "Git not found. Installing..."
  sudo pacman -S --noconfirm git || die "Could not install git."
fi

# Check if we are already in the dotfiles folder
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(basename "$SCRIPT_DIR")" = "installs" ]; then
  PARENT_DIR="$(dirname "$SCRIPT_DIR")"
else
  PARENT_DIR="$SCRIPT_DIR"
fi

if [ -d "$PARENT_DIR/kitty" ] && [ -d "$PARENT_DIR/fish" ]; then
  DOTFILES_DIR="$PARENT_DIR"
  echo -e "${GREEN}Running directly from the cloned folder: $DOTFILES_DIR${NC}"
else
  DOTFILES_DIR="$HOME/$REPO_NAME"
  # If the folder does not exist, clone it
  if [ ! -d "$DOTFILES_DIR" ]; then
    echo -e "${GREEN}Cloning repository from GitHub ($GITHUB_USER)...${NC}"
    git clone "https://github.com/$GITHUB_USER/$REPO_NAME.git" "$DOTFILES_DIR" || die "Could not clone the repository."
  else
    echo -e "${GREEN}Dotfiles folder already exists. Updating...${NC}"
    git -C "$DOTFILES_DIR" pull ||
      echo -e "${RED}Warning: git pull failed, continuing with the local version.${NC}"
  fi
fi

# If stow is not installed, install it (needed for symlinking)
if ! command -v stow &>/dev/null; then
  echo "Stow not found. Installing..."
  sudo pacman -S --noconfirm stow || die "Could not install stow."
fi

# --- 3. Ensuring Fish is installed ---
if ! command -v fish &>/dev/null; then
  echo -e "${BLUE}Fish shell not found. Installing...${NC}"
  sudo pacman -S --noconfirm fish || die "Could not install fish."
fi

# --- 4. Applying Configs (Stow) ---
echo -e "${BLUE}Linking dotfiles using Stow...${NC}"

# Ensure the ~/.config directory exists
mkdir -p "$HOME/.config"

cd "$DOTFILES_DIR" || die "Cannot open $DOTFILES_DIR."

# List of folders to link
STOW_DIRS=(
  "fastfetch"
  "lazygit"
  "yazi"
  "kitty"
  "btop"
  "starship"
  "fish"
  "git"
  "nvim"
  "tmux"
)

# Rename a path to .bak (or .bak.1, .bak.2, ... so older backups are never touched)
backup_path() {
  local target="$1" backup="$1.bak" n=1
  while [ -e "$backup" ] || [ -L "$backup" ]; do
    backup="$target.bak.$n"
    n=$((n + 1))
  done
  echo -e "${BLUE}Backing up: $target -> $backup${NC}"
  mv "$target" "$backup"
}

# Back up only the files that would block stow. Existing folders stay in place,
# together with files that are not in the repo (fish_variables, state.yml, ...).
backup_conflicts() {
  local package="$1" repo file path part
  local -a files parts
  repo="$(readlink -f "$DOTFILES_DIR")"
  mapfile -d '' files < <(cd "$package" && find . -mindepth 1 \( -type f -o -type l \) ! -name .gitignore -printf '%P\0')

  for file in "${files[@]}"; do
    path="$HOME"
    IFS='/' read -ra parts <<<"$file"
    for part in "${parts[@]}"; do
      path="$path/$part"
      if [ -L "$path" ]; then
        # Links into the repo belong to stow, any other link is in the way
        case "$(readlink -m "$path")" in
          "$repo"/*) ;;
          *) [ "$path" = "$HOME/.config" ] || backup_path "$path" || return 1 ;;
        esac
        break
      elif [ -d "$path" ] && [ "$path" != "$HOME/$file" ]; then
        continue
      elif [ -e "$path" ]; then
        backup_path "$path" || return 1
        break
      else
        break
      fi
    done
  done
}

FAILED=()
for dir in "${STOW_DIRS[@]}"; do
  if [ ! -d "$dir" ]; then
    echo -e "${RED}Folder '$dir' does not exist in dotfiles.${NC}"
    FAILED+=("$dir")
    continue
  fi
  echo -e "${GREEN}Stowing: $dir${NC}"
  if ! backup_conflicts "$dir" || ! stow --restow --target="$HOME" "$dir"; then
    FAILED+=("$dir")
  fi
done

# tmux.conf loads its plugins through TPM
TPM_DIR="$HOME/.tmux/plugins/tpm"
if [ ! -d "$TPM_DIR" ]; then
  echo -e "${BLUE}Installing the tmux plugin manager (TPM)...${NC}"
  git clone --depth 1 https://github.com/tmux-plugins/tpm "$TPM_DIR" || FAILED+=("tpm")
fi

# --- 5. Switching Shell ---
if [ -f /usr/bin/fish ]; then
  CURRENT_SHELL=$(basename "$SHELL")
  if [ "$CURRENT_SHELL" != "fish" ]; then
    echo -e "${BLUE}Changing default shell to Fish...${NC}"
    sudo chsh -s /usr/bin/fish "$USER" || FAILED+=("default shell")
  fi
else
  echo -e "${RED}Warning: Fish shell is not installed, cannot switch default shell.${NC}"
fi

if [ "${#FAILED[@]}" -gt 0 ]; then
  die "Setup finished with problems: ${FAILED[*]}"
fi

echo -e "${GREEN}DONE! Dotfiles and Stow setup completed.${NC}"
