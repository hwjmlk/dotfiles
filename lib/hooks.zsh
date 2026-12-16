# ~/.config/zsh/lib/hooks.zsh —— 首个 prompt 后加载的 mise / direnv hooks。
[[ -o interactive ]] || return

# mise chpwd hook。
if (( $+commands[mise] )); then
  eval "$(command mise activate zsh)"
fi

# direnv hook。
if (( $+commands[direnv] )); then
  eval "$(command direnv hook zsh)"
fi
