# ~/.config/zsh/lib/plugins.zsh
# Turbo 插件（延迟加载）
# 由 .zshrc source（core.zsh 之后）

# 提示符：Powerlevel10k
zinit ice depth=1
zinit light romkatv/powerlevel10k

# fzf-tab：补全菜单增强
zinit ice wait'0' lucid
zinit light Aloxaf/fzf-tab

# zsh-autosuggestions：灰色行内建议
zinit ice wait'0a' lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# fast-syntax-highlighting：命令行语法高亮
zinit ice wait'0b' lucid
zinit light zdharma-continuum/fast-syntax-highlighting

# zsh-you-should-use：执行命令时提醒已有别名（仅提示，不拦截）
# 注意：YSU 的 hardcore 检查是 (( ${+YSU_HARDCORE} )) —— 只判断变量是否存在、不看值。
# 因此设 YSU_HARDCORE=0 照样触发 hardcore（ kill -s INT 打断命令）。
# 要关闭 hardcore，必须完全 unset 该变量，不要赋任何值。
export YSU_MESSAGE_FORMAT="💡 别名提醒: %alias_type %command → %alias"
unset YSU_HARDCORE
zinit ice wait'2' lucid atload'source "$ZDOTDIR/lib/ysu-abbr.zsh"'
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写展开（输入简写 + 空格自动展开，atload 里定义所有缩写）
# ABBR_FORCE 仅在本文件加载期间开启：zsh-abbr v6 的 _abbr:util_check_command
# 会静默拒绝与已存在命令同名的缩写（ls/cat/grep/find/diff/du/top/ps/fd/cc 等），
# 不加 force 这些缩写永远不会生效。加载完立刻复位，保留用户交互式 abbr 的安全警告。
zinit ice wait'0' lucid atload'ABBR_FORCE=1; source "$ZDOTDIR/lib/abbr.zsh" >/dev/null 2>&1; ABBR_FORCE=0'
zinit light olets/zsh-abbr

# 标记：Turbo 插件加载完成
typeset -g _ZSH_PLUGINS_LOADED=1
