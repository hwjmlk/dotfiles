# ~/.config/zsh/lib/completion.zsh
# 补全初始化：zinit completions、carapace、fzf-tab、zicompinit
# 由 .zshrc source（core.zsh 之后）

# 补全缓存目录
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompcache"
zstyle ':fzf-tab:*' fzf-flags --height=60% --border

# 兜底补全目录（按需生成的补全脚本存放处）
compdir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
[[ -d "$compdir" ]] || mkdir -p "$compdir"
fpath=("$compdir" $fpath)

# zinit 补全系统
autoload -Uz _zinit
zinit ice lucid nocompletions
zinit light zsh-users/zsh-completions

# carapace：通用补全引擎（支持 300+ 命令）
if (( $+commands[carapace] )); then
  zinit ice lucid wait'0'
  zinit light rsteube/carapace-bin
  zstyle ':completion:*' format $'\e[2;37m-- %d --\e[0m'
  zstyle ':completion:*:git:*' group-order 'main commands' 'alias commands' 'external commands'
fi

# fzf-tab 样式微调
zstyle ':fzf-tab:*' switch-group ',' '.'
zstyle ':fzf-tab:*' prefix ''
zstyle ':fzf-tab:*' continuous-trigger '/'
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:z:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:git-checkout:*' fzf-preview 'git log --oneline --graph --color=always -30 $word'
zstyle ':fzf-tab:complete:git-diff:*' fzf-preview 'git diff --color=always $word'
zstyle ':fzf-tab:complete:*:*' fzf-preview 'bat --color=always --style=plain --paging=never $realpath 2>/dev/null || eza -1 --color=always --icons=auto $realpath 2>/dev/null'

# 首次运行时补全 dump 不存在，zicompinit 会重建；随后直接复用缓存
zicompinit
zicdreplay
(( ${+_comps} )) && _comps["zinit"]=_zinit

# carapace: 在 compinit 后绑定 menuselect keymap（此时 keymap 已存在）
if (( $+commands[carapace] )); then
  bindkey -M menuselect '^[^M' .accept-line 2>/dev/null
fi

# 额外命令补全（按需生成，且只在文件缺失时才生成）
# carapace 存在时由它统一提供，无需逐个生成。
# 曾无条件每次启动重跑 5 个进程并 wait 阻塞，已改为存在性守卫。
if (( ! $+commands[carapace] )); then
  for cmd in mise uv docker kubectl gh; do
    (( $+commands[$cmd] )) || continue
    [[ -s "$compdir/_$cmd" ]] && continue
    $cmd completion zsh > "$compdir/_$cmd" 2>/dev/null &
  done
  wait
fi