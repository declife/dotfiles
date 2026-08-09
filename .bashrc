#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ll='ls -al'
PS1='[\u@\h \W]\$ '

alias config="/usr/bin/git --git-dir=/home/liam/.dotfiles/ --work-tree=/home/liam"
alias wallpaper="ls -al $HOME/.var/app/com.valvesoftware.Steam/data/Steam/steamapps/workshop/content/431960"

eval "$(starship init bash)"
