# ~/.config/zsh/lib/hooks.zsh —— 交互式 shell 专属的 hook（约 73ms）。
# 由 .zshrc 用一次性 precmd 延迟到首个 prompt 后执行，不占启动时间。

[[ -o interactive ]] || return

# mise：chpwd hook。shims 已由 .zshenv 放进 PATH，脚本不依赖它。
if (( $+commands[mise] )); then
  eval "$(mise activate zsh)"
fi

# direnv：.envrc 自动加载
if (( $+commands[direnv] )); then
  eval "$(direnv hook zsh)"
fi
