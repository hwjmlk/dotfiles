# ~/.config/zsh/lib/tools/zellij.zsh
# zellij 集成：Ctrl+Z 会话管理 / fg 切换
# 由 .zshrc 条件 source

# 仅在交互式 shell 生效
[[ -o interactive ]] || return
(( $+commands[zellij] )) || return

zellij_widget() {
  if [[ -n $ZELLIJ ]]; then
    BUFFER="zellij action toggle-floating-panes"
  else
    BUFFER="zellij attach -c main"
  fi
  zle accept-line
}
zle -N zellij_widget
bindkey '^Z' zellij_widget  # Ctrl+Z