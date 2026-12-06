# ~/.config/zsh/lib/tools/lazygit.zsh
# lazygit 集成：Ctrl+G 启动
# 由 .zshrc 条件 source

# 仅在交互式 shell 生效
[[ -o interactive ]] || return
(( $+commands[lazygit] )) || return

lazygit_widget() {
  BUFFER="lazygit"
  zle accept-line
}
zle -N lazygit_widget
bindkey '^G' lazygit_widget  # Ctrl+G