# ~/.config/zsh/lib/completion.zsh —— 补全初始化（zinit completions、carapace、fzf-tab）。

# 补全缓存
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompcache"
zstyle ':fzf-tab:*' fzf-flags --height=60% --border

# 按需生成的补全脚本目录
compdir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
[[ -d "$compdir" ]] || mkdir -p "$compdir"
fpath=("$compdir" $fpath)

autoload -Uz _zinit
zinit ice lucid nocompletions
zinit light zsh-users/zsh-completions

# carapace 的补全函数由 Homebrew 提供（经 .zshenv 的 fpath）
if (( $+commands[carapace] )); then
  zstyle ':completion:*' format $'\e[2;37m-- %d --\e[0m'
  zstyle ':completion:*:git:*' group-order 'main commands' 'alias commands' 'external commands'
fi

# fzf-tab 样式与预览
zstyle ':fzf-tab:*' switch-group ',' '.'
zstyle ':fzf-tab:*' prefix ''
zstyle ':fzf-tab:*' continuous-trigger '/'
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:z:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:git-checkout:*' fzf-preview 'git log --oneline --graph --color=always -30 $word'
zstyle ':fzf-tab:complete:git-diff:*' fzf-preview 'git diff --color=always $word'
zstyle ':fzf-tab:complete:*:*' fzf-preview 'bat --color=always --style=plain --paging=never $realpath 2>/dev/null || eza -1 --color=always --icons=auto $realpath 2>/dev/null'

zicompinit
zicdreplay
(( ${+_comps} )) && _comps["zinit"]=_zinit

# menuselect keymap 要等 compinit 之后才存在
if (( $+commands[carapace] )); then
  bindkey -M menuselect '^[^M' .accept-line 2>/dev/null
fi

# 没有 carapace 时，逐个生成常用命令的补全
if (( ! $+commands[carapace] )); then
  for cmd in mise uv docker kubectl gh; do
    (( $+commands[$cmd] )) || continue
    [[ -s "$compdir/_$cmd" ]] && continue
    $cmd completion zsh > "$compdir/_$cmd" 2>/dev/null &
  done
  wait
fi
