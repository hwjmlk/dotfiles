# ~/.config/zsh/lib/tools.zsh —— 外部工具集成，每节都按命令存在性与交互性守卫。

# zoxide：目录跳转（Alt+C）
if [[ -o interactive ]] && (( $+commands[zoxide] )); then
  _zsh_cached_init zoxide zoxide init zsh || eval "$(zoxide init zsh)"

  zoxide_cd() {
    local dir
    dir=$(zoxide query -i -- "$LBUFFER") || return
    BUFFER="cd ${(q)dir}"
    zle accept-line
  }
  zle -N zoxide_cd
  bindkey '^[c' zoxide_cd
fi

# television：文件/历史选择器（Ctrl+T / Ctrl+R）
if [[ -o interactive ]] && (( $+commands[tv] )); then
  _zsh_cached_init tv tv init zsh || eval "$(tv init zsh)"
fi

# lazygit：Ctrl+G
if [[ -o interactive ]] && (( $+commands[lazygit] )); then
  lazygit_widget() {
    BUFFER="lazygit"
    zle accept-line
  }
  zle -N lazygit_widget
  bindkey '^G' lazygit_widget
fi

# zellij：Ctrl+Z
if [[ -o interactive ]] && (( $+commands[zellij] )); then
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
fi
