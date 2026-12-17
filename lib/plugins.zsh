# ~/.config/zsh/lib/plugins.zsh —— zinit 插件清单。
# 视觉类插件 Turbo 延迟加载（wait'0'：首个 prompt 前就绪，不占启动耗时）。
# zsh-abbr 同步加载：缩写需在 -c 脚本中同样可用，且其开销很小（约 3ms）。

# fzf-tab：补全菜单增强。
zinit ice wait'0' lucid
zinit light Aloxaf/fzf-tab

# zsh-autosuggestions：行内历史建议。
zinit ice wait'0' lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# fast-syntax-highlighting：语法高亮。
zinit ice wait'0' lucid
zinit light zdharma-continuum/fast-syntax-highlighting

# zsh-you-should-use：提示可用的缩写/别名。
# YSU_HARDCORE 只判断变量是否存在，设成 0 也会触发，必须 unset。
YSU_MESSAGE_FORMAT="%alias_type %command → %alias"
unset YSU_HARDCORE
zinit ice wait'0' lucid
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写引擎与 YSU 适配（同步，见文件头）。
_zsh_load_abbrs() {
  source "$ZDOTDIR/lib/abbr.zsh"
  source "$ZDOTDIR/lib/ysu-abbr.zsh"
}
zinit ice lucid atload'_zsh_load_abbrs'
zinit light olets/zsh-abbr
unfunction _zsh_load_abbrs

# hooks：首个 prompt 后一次性加载 mise / direnv。
zinit ice wait'0' lucid atload'source "$ZDOTDIR/lib/hooks.zsh"'
zinit light zdharma-continuum/null
