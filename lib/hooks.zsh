# ~/.config/zsh/lib/hooks.zsh —— 首个 prompt 后加载的 mise / direnv hooks。
[[ -o interactive ]] || return

# mise chpwd hook。
eval "$(command mise activate zsh)"

# direnv hook。
eval "$(command direnv hook zsh)"
