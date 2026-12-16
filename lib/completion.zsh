# ~/.config/zsh/lib/completion.zsh —— 补全、carapace 与 fzf-tab 配置。

# ── 基础设置 ──
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || command mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompcache"
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':fzf-tab:*' fzf-flags --height=60% --border
setopt ALWAYS_TO_END COMPLETE_IN_WORD

typeset -gU fpath
compdir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
[[ -d "$compdir" ]] || command mkdir -p "$compdir"
fpath=("$compdir" $fpath)

# ── zinit 补全插件 ──
autoload -Uz _zinit
if (( $+functions[zinit] )); then
  zinit ice lucid nocompletions
  zinit light zsh-users/zsh-completions
fi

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

# ── compinit ──
# 须在 compinit 之前生成，本次启动才会纳入。
if (( ! $+commands[carapace] )); then
  for _zsh_cmd in mise uv docker kubectl gh; do
    (( $+commands[$_zsh_cmd] )) || continue
    [[ -s "$compdir/_$_zsh_cmd" ]] && continue
    _zsh_tmp="$compdir/_$_zsh_cmd.$$"
    if "$_zsh_cmd" completion zsh >|"$_zsh_tmp" 2>/dev/null; then
      command mv -f -- "$_zsh_tmp" "$compdir/_$_zsh_cmd"
    else
      command rm -f -- "$_zsh_tmp"
    fi
  done
  unset _zsh_cmd _zsh_tmp
fi

if (( $+functions[zinit] )); then
  zicompinit
  zicdreplay
  (( ${+_comps} )) && _comps["zinit"]=_zinit
else
  autoload -Uz compinit
  compinit -C
fi

# menuselect keymap 在 compinit 之后才存在。
bindkey -M menuselect '^[^M' .accept-line 2>/dev/null

unset compdir
