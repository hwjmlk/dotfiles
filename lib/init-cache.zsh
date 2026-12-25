# ~/.config/zsh/lib/init-cache.zsh —— 外部工具 init 输出缓存函数。
# 纯内建逻辑，独立成文件以便在 core / completion / tools 之前最先加载。

# 按二进制路径、mtime 与参数生成缓存键，任一变化即自动重建缓存。
# 注意：此处严禁使用 `emulate -L zsh`（会开启 LOCAL_OPTIONS），否则被 source 的
# init 脚本中的全局选项（如 starship 的 `setopt promptsubst`）会在函数返回时被还原。
_zsh_cached_init() {
  local name="$1" bin
  shift
  bin="${commands[$1]:-}"
  [[ -n "$bin" ]] || return 1
  local dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"
  local file="$dir/$name.zsh"
  [[ -d "$dir" ]] || command mkdir -p "$dir"

  local key="$bin $*"
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    local -a st
    zstat -A st +mtime -- "$bin" 2>/dev/null && key+=" $st[1]"
    # 可选外部依赖（如 carapace 的 overlays 目录）：调用方设置 _ZSH_INIT_CACHE_DEPS 后清除。
    # 目录 mtime 只在增删条目时变化，原地编辑文件不变；故同时取目录内最新条目的 mtime 一并纳入 key。
    if (( ${#_ZSH_INIT_CACHE_DEPS[@]} )); then
      local dep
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

  local head=
  [[ -r "$file" ]] && IFS= read -r head < "$file"
  if [[ "$head" != "# $key" ]]; then
    local tmp="$file.$$"
    if { print -r -- "# $key"; "$@"; } >|"$tmp" 2>/dev/null; then
      command mv -f -- "$tmp" "$file" || { command rm -f -- "$tmp"; return 1 }
    else
      command rm -f -- "$tmp"
      return 1
    fi
  fi
  source "$file"
}
