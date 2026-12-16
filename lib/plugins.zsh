# ~/.config/zsh/lib/plugins.zsh —— zinit 插件清单。
# 同步加载：Turbo 在首提示符后 cd 到插件目录，
# macOS Terminal 会把瞬时 cwd 显示在标签标题上。
# fzf-tab：补全菜单增强。
zinit ice lucid
zinit light Aloxaf/fzf-tab

# zsh-autosuggestions：行内历史建议。
zinit ice lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# fast-syntax-highlighting：语法高亮。
zinit ice lucid
zinit light zdharma-continuum/fast-syntax-highlighting

# zsh-you-should-use：提示可用的缩写/别名。
# YSU_HARDCORE 只判断变量是否存在，设成 0 也会触发，必须 unset。
YSU_MESSAGE_FORMAT="%alias_type %command → %alias"
unset YSU_HARDCORE
zinit ice lucid
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写引擎与 YSU 适配。
# ABBR_FORCE 供 abbr.zsh 回退到 abbr -S 时绕过同名命令检查。
_zsh_load_abbrs() {
  ABBR_FORCE=1
  source "$ZDOTDIR/lib/abbr.zsh" >/dev/null 2>&1
  source "$ZDOTDIR/lib/ysu-abbr.zsh"
  ABBR_FORCE=0
}
zinit ice lucid atload'_zsh_load_abbrs'
zinit light olets/zsh-abbr
unfunction _zsh_load_abbrs
