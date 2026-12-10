# ~/.config/zsh/lib/plugins.zsh —— Turbo 插件（延迟加载）。提示符是 starship，不是 zinit 插件。

# fzf-tab：补全菜单增强
zinit ice wait'0' lucid
zinit light Aloxaf/fzf-tab

# zsh-autosuggestions：灰色行内建议
zinit ice wait'0a' lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# fast-syntax-highlighting：命令行语法高亮
zinit ice wait'0b' lucid
zinit light zdharma-continuum/fast-syntax-highlighting

# zsh-you-should-use：提醒有更短的别名可用。
# YSU_HARDCORE 只判断变量是否存在，设成 0 也会触发，必须 unset。
export YSU_MESSAGE_FORMAT="%alias_type %command → %alias"
unset YSU_HARDCORE
zinit ice wait'2' lucid
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写展开。ABBR_FORCE 只在加载期间开：
# zsh-abbr 会静默丢弃与已存在命令同名的缩写（ls/cat/cc 等），不开就永远不生效。
zinit ice wait'0' lucid atload'ABBR_FORCE=1; source "$ZDOTDIR/lib/abbr.zsh" >/dev/null 2>&1; source "$ZDOTDIR/lib/ysu-abbr.zsh"; ABBR_FORCE=0'
zinit light olets/zsh-abbr

