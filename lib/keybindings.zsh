# ~/.config/zsh/lib/keybindings.zsh
# 核心交互与键位：通用键位 + widget 定义
# 由 .zshrc source（completion.zsh 之后）
# 工具专用绑定已移至 lib/tools/*.zsh
# OMZ git snippet 已移除，git 缩写由 lib/abbr.zsh 统一管理，自定义函数在 functions.zsh

# ── 历史搜索：Ctrl+P/Ctrl+N 前缀匹配 ──
bindkey '^P' history-beginning-search-backward
bindkey '^N' history-beginning-search-forward

# ── 行首/行尾：Ctrl+A/Ctrl+E（默认已有）──

# ── 清屏：Ctrl+L（默认已有）──

# ── Ctrl+X Ctrl+F：在编辑器中打开文件（television 选择）──
edit_file_widget() {
  local file
  file=$(command tv files) || return
  [[ -n "$file" ]] && BUFFER="${EDITOR:-nvim} ${(q)file}" && zle accept-line
}
zle -N edit_file_widget
bindkey '^X^F' edit_file_widget

# ── Ctrl+X Ctrl+R：重新加载 zsh 配置 ──
reload_zsh_widget() {
  BUFFER="exec zsh -l"
  zle accept-line
}
zle -N reload_zsh_widget
bindkey '^X^R' reload_zsh_widget

# ── Alt+Enter：在新行执行当前命令（保留当前行）──
bindkey '^[^M' accept-and-hold

# ── Ctrl+Space：接受 autosuggestion（部分终端可能冲突，可选）──
# bindkey '^ ' autosuggest-accept

# ── 复制当前命令到剪贴板：Ctrl+X Ctrl+C ──
copy_cmd_widget() {
  print -rn -- "$BUFFER" | pbcopy
  zle -M "已复制到剪贴板：$BUFFER"
}
zle -N copy_cmd_widget
bindkey '^X^C' copy_cmd_widget

# ── 粘贴剪贴板：Ctrl+X Ctrl+V ──
paste_cmd_widget() {
  LBUFFER+=$(pbpaste)
}
zle -N paste_cmd_widget
bindkey '^X^V' paste_cmd_widget