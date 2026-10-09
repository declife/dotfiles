#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ll='LC_COLLATE=C ls -Al --color=auto'
PS1='[\u@\h \W]\$ '

alias config='git --git-dir="$HOME/.dotfiles" --work-tree="$HOME"'
alias wallpaper="cd $HOME/.local/share/Steam/steamapps/workshop/content/431960"
alias nil='emacs -nw --no-desktop'

eval "$(starship init bash)"

export PATH="$HOME/.local/bin:$PATH"
