# Show system info on startup
fastfetch

# Initialize Starship and Zoxide
eval "$(starship init zsh)"
eval "$(zoxide init zsh)"

# --- ALIASES ---
alias ll='ls -l'
alias la='ls -la'
alias update='shelly -U'
alias y='yazi'
alias vi='nvim'
alias q='exit'
alias off='poweroff'
alias cl='clear'
alias ff='fastfetch'
alias dot='cd ~/dotfiles'
alias lg='lazygit'

# --- OH MY ZSH ---
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="" # The prompt comes from Starship
plugins=(
	git
	zsh-syntax-highlighting
	sudo
	web-search
	zsh-autosuggestions
	fzf
)
source $ZSH/oh-my-zsh.sh

# --- ENVIRONMENT ---
export EDITOR='nvim'
export PATH=$PATH:$HOME/.spicetify

# Machine-specific settings, not tracked in git
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
