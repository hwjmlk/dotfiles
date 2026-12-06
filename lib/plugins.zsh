# ~/.config/zsh/lib/plugins.zsh
# Turbo 插件（延迟加载）
# 由 .zshrc source（keybindings.zsh 之后）
# abbr 缩写定义已移至 lib/abbr.zsh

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

# zoxide：目录跳转（实际 init 只在 lib/tools/zoxide.zsh 做一次，这里不再重复）
# 曾用 OMZ snippet 预加载，实测导致 chpwd_functions 出现 3 个 zoxide 钩子，已移除。

# television：文件/历史选择器（实际 init 在 lib/tools/tv.zsh，由 .zshrc 直接 source）
# zinit ice wait'1' lucid
# zinit snippet "$ZDOTDIR/lib/tools/tv.zsh"

# YSU 配置（必须在插件加载前 export）
export YSU_MESSAGE_FORMAT="💡 别名提醒: %alias_type %command → %alias"
export YSU_HARDCORE=0

# zsh-you-should-use：执行命令时提醒已有别名（仅提示，不拦截）
zinit ice wait'2' lucid
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写展开（输入简写 + 空格自动展开，atload 里定义所有缩写）
# 必须走 wait：实测同步加载耗时 252ms，占启动总耗时一半以上。
# atload 本身就是「插件加载完成后执行」的回调，与是否延迟加载无关，
# 因此延迟不会影响 lib/abbr.zsh 的定义时机（该文件另有 abbr 函数存在性守卫）。
#
# ABBR_FORCE 仅在本文件加载期间开启，原因见 lib/abbr.zsh 头部说明：
# zsh-abbr v6 的 _abbr:util_check_command 会静默拒绝与已存在命令同名的缩写
# （ls/cat/grep/find/diff/du/top/ps/fd/cc 等全部会被丢弃），
# 不加 force 这些缩写永远不会生效。加载完立刻复位，保留用户交互式 abbr 的安全警告。
zinit ice wait'0' lucid atload'ABBR_FORCE=1; source "$ZDOTDIR/lib/abbr.zsh" >/dev/null 2>&1; ABBR_FORCE=0'
zinit light olets/zsh-abbr

# 标记：Turbo 插件加载完成
typeset -g _ZSH_PLUGINS_LOADED=1