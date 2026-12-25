# ~/.config/zsh/lib/tools.zsh —— 外部工具集成。
[[ -o interactive ]] || return 0

# zoxide：Alt+C 目录跳转。缺失时跳过，不劫持键位。
if (( $+commands[zoxide] )); then
  _zsh_cached_init zoxide zoxide init zsh || eval "$(command zoxide init zsh)"
  zoxide_cd() {
    local dir
    dir=$(command zoxide query -i -- "$LBUFFER") || return
    BUFFER="cd ${(q)dir}"
    zle accept-line
  }
  zle -N zoxide_cd
  bindkey '^[c' zoxide_cd
fi

# television：Ctrl+T / Ctrl+R。
if (( $+commands[tv] )); then
  _zsh_cached_init tv tv init zsh || eval "$(command tv init zsh)"
fi

# lazygit：Ctrl+G。缺失时保留原生 send-break。
if (( $+commands[lazygit] )); then
  lazygit_widget() {
    BUFFER="lazygit"
    zle accept-line
  }
  zle -N lazygit_widget
  bindkey '^G' lazygit_widget
fi

# zellij：Ctrl+Z。缺失时保留原生挂起前台任务语义。
if (( $+commands[zellij] )); then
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
