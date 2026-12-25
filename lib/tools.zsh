# ~/.config/zsh/lib/tools.zsh —— 外部工具集成。
[[ -o interactive ]] || return 0

# zoxide：Alt+C 目录跳转。
# 缓存失败（或缓存损坏）时回退直接 eval，与其它 init 工具保持一致。
_zsh_cached_init zoxide zoxide init zsh || { (( $+commands[zoxide] )) && eval "$(command zoxide init zsh)"; }

zoxide_cd() {
  local dir
  dir=$(command zoxide query -i -- "$LBUFFER") || return
  BUFFER="cd ${(q)dir}"
  zle accept-line
}
zle -N zoxide_cd
bindkey '^[c' zoxide_cd

# television：Ctrl+T / Ctrl+R。
_zsh_cached_init tv tv init zsh || { (( $+commands[tv] )) && eval "$(command tv init zsh)"; }

# lazygit：Ctrl+G。
lazygit_widget() {
  BUFFER="lazygit"
  zle accept-line
}
zle -N lazygit_widget
bindkey '^G' lazygit_widget

# zellij：Ctrl+Z。
zellij_widget() {
  if [[ -n $ZELLIJ ]]; then
    BUFFER="zellij action toggle-floating-panes"
  else
    BUFFER="zellij attach -c main"
  fi
  zle accept-line
}
zle -N zellij_widget
bindkey '^Z' zellij_widget
