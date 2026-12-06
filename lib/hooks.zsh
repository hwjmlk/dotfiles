# ~/.config/zsh/lib/hooks.zsh
# 交互式 shell 专属的外部命令 hook。
# 由 .zshrc 通过 zinit Turbo（wait'0'）延迟加载：首个 prompt 显示后才执行，
# 因此其 ~73ms 成本不再占用启动耗时（mise ~59ms + direnv ~14ms）。
#
# 为什么不放 .zshenv：.zshenv 被每个 zsh 进程读取（含脚本），必须零外部命令。
# 为什么不放 .zprofile：登录 shell 才会读它，非登录交互 shell（IDE 集成终端等）
#   会彻底丢失 mise 的 chpwd hook 与 direnv，导致进项目目录不自动切运行时版本。

[[ -o interactive ]] || return

# ── mise：chpwd hook、任务、exec ──
# shims 已由 .zshenv 放进 PATH，
# 所以脚本与非交互场景不依赖此 hook 也能用到 mise 管理的运行时。
if (( $+commands[mise] )); then
  eval "$(mise activate zsh)"
fi

# ── direnv：项目级 .envrc 自动加载 ──
if (( $+commands[direnv] )); then
  eval "$(direnv hook zsh)"
fi
