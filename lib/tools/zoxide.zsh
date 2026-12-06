# ~/.config/zsh/lib/tools/zoxide.zsh
# zoxide 集成：init + Alt+C 绑定
# 由 .zshrc 条件 source

# 仅在交互式 shell 生效
[[ -o interactive ]] || return
(( $+commands[zoxide] )) || return

# 初始化 zoxide（全配置唯一一次 init，实测净成本约 6ms）
eval "$(zoxide init zsh)"

# Alt+C：zoxide 目录跳转（fzf 交互式选择）
zoxide_cd() {
  local dir
  dir=$(zoxide query -i -- "$LBUFFER") || return
  BUFFER="cd ${(q)dir}"
  zle accept-line
}
zle -N zoxide_cd
bindkey '^[c' zoxide_cd  # Alt+C