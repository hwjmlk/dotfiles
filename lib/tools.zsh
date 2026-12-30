# ~/.config/zsh/lib/tools.zsh —— 外部工具集成。
[[ -o interactive ]] || return 0

# zoxide：Alt+C 目录跳转。缺失时跳过，不劫持键位。
if (( $+commands[zoxide] )); then
  _zsh_cached_init zoxide zoxide init zsh || eval "$(command zoxide init zsh)"
  _zsh_widget_zoxide_cd() {
    local dir
    dir=$(command zoxide query -i -- "$LBUFFER") || return
    BUFFER="cd ${(q)dir}"
    zle accept-line
  }
  zle -N _zsh_widget_zoxide_cd
  bindkey '^[c' _zsh_widget_zoxide_cd
fi

# television：Ctrl+T / Ctrl+R。
if (( $+commands[tv] )); then
  _zsh_cached_init tv tv init zsh || eval "$(command tv init zsh)"
fi

# lazygit：Ctrl+G。缺失时保留原生 send-break。
if (( $+commands[lazygit] )); then
  _zsh_widget_lazygit() {
    BUFFER="lazygit"
    zle accept-line
  }
  zle -N _zsh_widget_lazygit
  bindkey '^G' _zsh_widget_lazygit
fi

# zellij：Ctrl+Z。缺失时保留原生挂起前台任务语义。
if (( $+commands[zellij] )); then
  _zsh_widget_zellij() {
    if [[ -n $ZELLIJ ]]; then
      BUFFER="zellij action toggle-floating-panes"
    else
      BUFFER="zellij attach -c main"
    fi
    zle accept-line
  }
  zle -N _zsh_widget_zellij
  bindkey '^Z' _zsh_widget_zellij
fi
