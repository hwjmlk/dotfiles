# ~/.config/zsh/lib/tools/tv.zsh
# television zsh 集成：init + ^T/^R 绑定
# 由 .zshrc 条件 source（plugins.zsh 中也以 snippet 方式加载，二选一即可）

# 仅在交互式 shell 生效
[[ -o interactive ]] || return
(( $+commands[tv] )) || return

# 加载 television 补全与键位（避免进程替换，改用 eval）
eval "$(tv init zsh)"

# 注：television 默认绑定：
#   ^T  -> 文件/目录搜索
#   ^R  -> 历史搜索
#   Alt+C -> 目录跳转（若启用 zoxide 集成）
# 我们在 zoxide.zsh 中单独绑定 Alt+C，避免冲突