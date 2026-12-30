# ~/.config/zsh/lib/init-cache.zsh —— 外部工具 init 输出缓存函数。
# 纯内建逻辑，独立成文件以便在 core / completion / tools 之前最先加载。

# 按二进制路径、mtime 与参数计算缓存键到 $REPLY（避免子 shell fork）。
# 独立纯计算函数不涉及 source 脚本，可安全使用 emulate -L zsh。
_zsh_init_cache_key() {
  emulate -L zsh
  local bin="${commands[$1]:-}"
  [[ -n "$bin" ]] || return 1
  # key 带缓存格式版本与过滤钩子身份：修改过滤逻辑或缓存格式后旧缓存自动失效。
  local key="v1 $bin $* filter=${_ZSH_INIT_CACHE_FILTER:-}" dep
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    local -a st
    zstat -A st +mtime -- "$bin" 2>/dev/null && key+=" $st[1]"
    # 可选外部依赖（如 carapace 的 overlays 目录）：调用方设置 _ZSH_INIT_CACHE_DEPS 后清除。
    # 目录 mtime 只在增删条目时变化，原地编辑文件不变；故同时取目录内最新条目的 mtime 一并纳入 key。
    if (( ${#_ZSH_INIT_CACHE_DEPS[@]} )); then
      local -a dst newest
      for dep in "${_ZSH_INIT_CACHE_DEPS[@]}"; do
        [[ -e "$dep" ]] || continue
        if [[ -d "$dep" ]]; then
          newest=("$dep" "$dep"/*(.Nom[1]))
        else
          newest=("$dep")
        fi
        zstat -A dst +mtime -- "$newest[1]" 2>/dev/null && key+=" $dep:$dst[1]"
        if (( ${#newest} > 1 )) && zstat -A dst +mtime -- "$newest[2]" 2>/dev/null; then
          key+=":$dst[1]"
        fi
      done
    fi
  fi
  REPLY="$key"
}

# 生成并原子替换缓存文件：先捕获命令输出再过滤，避免管道掩盖 "$@" 自身的非零退出码。
# 注意：同样不加 emulate -L zsh，保持与 _zsh_cached_init 一致的调用方选项上下文。
_zsh_write_init_cache() {
  local file="$1" key="$2" raw ok=0
  shift 2
  local tmp="$file.$$"
  if [[ -n "${_ZSH_INIT_CACHE_FILTER:-}" ]]; then
    if raw="$("$@")" 2>/dev/null; then
      { print -r -- "# $key"; print -r -- "$raw" | "$_ZSH_INIT_CACHE_FILTER"; } >|"$tmp" 2>/dev/null && ok=1
    fi
  else
    { print -r -- "# $key"; "$@"; } >|"$tmp" 2>/dev/null && ok=1
  fi
  if (( ! ok )) || ! command mv -f -- "$tmp" "$file"; then
    command rm -f -- "$tmp"
    return 1
  fi
}

# 按 key 复用或重建缓存并 source。严禁使用 emulate -L zsh（LOCAL_OPTIONS 会把 starship
# 等 init 脚本里的 setopt 如 promptsubst 在函数返回时还原掉）。
_zsh_cached_init() {
  local name="$1"
  shift
  _zsh_init_cache_key "$@" || return 1
  local key="$REPLY"
  local dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"
  local file="$dir/$name.zsh"
  if [[ ! -d "$dir" ]] && ! command mkdir -p "$dir"; then
    return 1
  fi

  local head=
  if [[ -r "$file" ]]; then
    IFS= read -r head < "$file"
  fi
  if [[ "$head" != "# $key" ]]; then
    _zsh_write_init_cache "$file" "$key" "$@" || return 1
  fi
  if ! source "$file" 2>/dev/null; then
    command rm -f -- "$file"
    return 1
  fi
}
