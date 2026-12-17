# ~/.config/zsh/lib/completion.zsh —— 补全、carapace 与 fzf-tab 配置。

# ── 基础设置 ──
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || command mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompcache"
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':fzf-tab:*' fzf-flags --height=60% --border
setopt ALWAYS_TO_END COMPLETE_IN_WORD

# ── 样式与预览 ──
zstyle ':completion:*' format $'\e[2;37m-- %d --\e[0m'
zstyle ':completion:*:git:*' group-order 'main commands' 'alias commands' 'external commands'

zstyle ':fzf-tab:*' switch-group ',' '.'
zstyle ':fzf-tab:*' prefix ''
zstyle ':fzf-tab:*' continuous-trigger '/'
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:z:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
zstyle ':fzf-tab:complete:git-checkout:*' fzf-preview 'git log --oneline --graph --color=always -30 $word'
zstyle ':fzf-tab:complete:git-diff:*' fzf-preview 'git diff --color=always $word'
zstyle ':fzf-tab:complete:*:*' fzf-preview 'bat --color=always --style=plain --paging=never $realpath 2>/dev/null || eza -1 --color=always --icons=auto $realpath 2>/dev/null'

autoload -Uz _zinit
if (( $+functions[zinit] )); then
  zicompinit
  zicdreplay
  _comps["zinit"]=_zinit
else
  autoload -Uz compinit
  compinit -C
fi

# ── carapace ──
# 输出是单条覆盖全部命令的 compdef，须在 compinit 之后加载；
# init 输出按二进制 mtime 缓存。
_zsh_cached_init carapace carapace _carapace zsh \
  || eval "$(carapace _carapace zsh)"

# menuselect keymap 在 compinit 之后才存在。
bindkey -M menuselect '^[^M' .accept-line 2>/dev/null
