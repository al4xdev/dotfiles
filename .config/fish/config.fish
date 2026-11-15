# ----------------------------------------------------------------------------
# Global and Local Variables
# ----------------------------------------------------------------------------
# Ranger file manager don't like global EDITOR :P
set -gx EDITOR micro
set -gx ENVIRONMENT micro
alias xdg-open='micro'

if [ "$fish_greeting" != "" ]
    set -U fish_greeting
end

if [ "$fish_color_autosuggestion" != '#aaaaaa' ]
    set -U fish_color_autosuggestion '#aaaaaa'
end

# ----------------------------------------------------------------------------
# PATH and Environment
# ----------------------------------------------------------------------------
# fish_add_path adds to PATH idempotently (no duplicates)

fish_add_path -g ~/.config/my_scripts
fish_add_path -g ~/.local/bin
fish_add_path -g ~/git/my/google-cloud-sdk/bin

# Downloads do Hugging Face (Unsloth, ComfyUI, scripts) ficam junto dos modelos em
# /home/old_mig, que vai inteiro para o SSD SATA no futuro. Só hub/ e xet/ mudam:
# HF_HOME (token de login) continua em ~/.cache/huggingface.
set -gx HF_HUB_CACHE /home/old_mig/huggingface/hub
set -gx HF_XET_CACHE /home/old_mig/huggingface/xet

if test -f ~/.cargo/env.fish
    source ~/.cargo/env.fish
end

# ----------------------------------------------------------------------------
# Aliases
# ----------------------------------------------------------------------------
# Replace ls with eza
set -l eza_opts --color=always --group-directories-first --icons
alias ls "eza -al $eza_opts"
alias la "eza -a $eza_opts"
alias ll "eza -l $eza_opts"
alias lt "eza -aT $eza_opts"
alias l. "eza -ald $eza_opts .*"

if not test -x /usr/bin/yay; and test -x /usr/bin/paru
    alias yay paru
end

# Common usage
alias .. 'cd ..'
alias ... 'cd ../..'
alias .... 'cd ../../..'
alias ..... 'cd ../../../..'
alias ...... 'cd ../../../../..'
alias big 'expac -H M "%m\t%n" | sort -h | nl'
alias dir 'dir --color=auto'
alias egrep 'ugrep -E --color=auto'
alias fgrep 'ugrep -F --color=auto'
alias fixpacman 'sudo rm /var/lib/pacman/db.lck'
alias gitpkg 'pacman -Q | grep -i "\-git" | wc -l'
alias grep 'ugrep --color=auto'
alias hw 'hwinfo --short'
alias ip 'ip -color'
alias jctl 'journalctl -p 3 -xb'
alias psmem 'ps auxf | sort -nr -k 4'
alias psmem10 'ps auxf | sort -nr -k 4 | head -10'
alias rip 'expac --timefmt="%Y-%m-%d %T" "%l\t%n %v" | sort | tail -200 | nl'
alias rmpkg 'sudo pacman -Rdd'
alias tarnow 'tar -acf'
alias untar 'tar -zxvf'
alias vdir 'vdir --color=auto'
alias wget 'wget -c'

# ----------------------------------------------------------------------------
# Abbreviations
# ----------------------------------------------------------------------------
# Model launchers moved to gen; retire expansions cached by older shells.
abbr --erase gmmax gmno gmmed gmrol gmlow qw

# ----------------------------------------------------------------------------
# Interactive Initialization
# ----------------------------------------------------------------------------
if status --is-interactive
    starship init fish | source
    if type -q fastfetch
        fastfetch
    end
end





# Added by Antigravity CLI installer
set -gx PATH "/home/alex/.local/bin" $PATH

# bun
set --export BUN_INSTALL "$HOME/.bun"
set --export PATH $BUN_INSTALL/bin $PATH
