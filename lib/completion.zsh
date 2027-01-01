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
# carapace 接管 git 补全后上下文为 complete:git:*（不经过原生 _git 的 git-checkout 子上下文）。
zstyle ':fzf-tab:complete:git:*' fzf-preview 'git log --oneline --graph --color=always -20 $word 2>/dev/null || git log --oneline --graph --color=always -20 2>/dev/null'
zstyle ':fzf-tab:complete:*:*' fzf-preview 'bat --color=always --style=plain --paging=never $realpath 2>/dev/null || eza -1 --color=always --icons=auto $realpath 2>/dev/null'

# site-functions 目录内容比 zcompdump 新时删掉旧 dump，确保 brew 升级/新装工具的补全一定被收录。
if zmodload -F zsh/stat b:zstat 2>/dev/null; then
  _zsh_dump_file="${ZINIT[ZCOMPDUMP_PATH]:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump}"
  if [[ -f "$_zsh_dump_file" ]]; then
    zstat -A _zsh_dump_st +mtime -- "$_zsh_dump_file" 2>/dev/null
    zstat -A _zsh_dir_st +mtime -- /opt/homebrew/share/zsh/site-functions 2>/dev/null
    if [[ -n ${_zsh_dir_st[1]:-} ]] && (( _zsh_dir_st[1] > ${_zsh_dump_st[1]:-0} )); then
      command rm -f -- "$_zsh_dump_file"
    fi
  fi
  unset _zsh_dump_file _zsh_dump_st _zsh_dir_st
fi

if (( $+functions[zinit] )); then
  autoload -Uz _zinit
  zicompinit
  zicdreplay
  _comps["zinit"]=_zinit
else
  # zinit 缺失时的降级：仍写 ZINIT[ZCOMPDUMP_PATH]（-C 与主路径一致，不写进仓库目录）
  autoload -Uz compinit
  compinit -C -d "${ZINIT[ZCOMPDUMP_PATH]:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump}"
fi

# ── carapace ──
# carapace 接管主流命令（如 git/docker/uv/kubectl），未覆盖的少数命令（如 cd/abbr）保留原生补全。
# 输出含 compdef，须在 compinit 之后加载；init 输出按二进制 mtime 缓存。
# overlays 目录影响 carapace 输出，_ZSH_INIT_CACHE_DEPS 把目录与其中最新文件的 mtime 纳入缓存 key。
if (( $+commands[carapace] )); then
  _ZSH_INIT_CACHE_DEPS=( "${XDG_CONFIG_HOME:-$HOME/.config}/carapace/overlays" )
  _zsh_cached_init carapace carapace _carapace zsh \
    || eval "$(carapace _carapace zsh)"
  unset _ZSH_INIT_CACHE_DEPS
fi

# menuselect keymap 在 compinit 之后才存在。
bindkey -M menuselect '^[^M' .accept-line 2>/dev/null
