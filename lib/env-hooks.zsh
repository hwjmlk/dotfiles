# ~/.config/zsh/lib/env-hooks.zsh —— mise 与 direnv 集成（同步加载）。
# 不走 Turbo wait'0' 的原因：
#   1) zinit Turbo 任务在 `zsh -i -c` 下不会派发，导致 JAVA_HOME 等 mise env 与 .envrc 缺失；
#   2) 同步加载后首 prompt 与用户第一行命令即可拿到完整环境。
# 非交互 shell 已由 .zshenv 的 mise shims 提供基础运行时，此处仅处理交互 shell。
[[ -o interactive ]] || return 0

if (( $+commands[mise] )); then
  # 缓存 mise activate 的静态 hook/函数定义以省去每次 ~20ms 的脚本生成开销。
  # 写缓存时剔除 `export PATH=...` / `export __MISE_ORIG_PATH=...` 快照行，避免跨会话覆盖当前 PATH；
  # 缓存内保留的 `_mise_hook --force` 会基于当前真实 PATH 注入 JAVA_HOME 与语言工具 bin 目录。
  _zsh_mise_activate_cached() {
    emulate -L zsh
    local bin="${commands[mise]}" dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"
    local file="$dir/mise_activate.zsh" head="" line raw
    local -a st
    zmodload -F zsh/stat b:zstat 2>/dev/null
    zstat -A st +mtime -- "$bin" 2>/dev/null
    local key="# clean-mise-activate $bin ${st[1]:-0}"
    [[ -r "$file" ]] && IFS= read -r head < "$file"
    if [[ "$head" != "$key" ]]; then
      [[ -d "$dir" ]] || command mkdir -p "$dir"
      raw="$(command "$bin" activate zsh 2>/dev/null)" || return 1
      local tmp="$file.$$"
      {
        print -r -- "$key"
        while IFS= read -r line; do
          [[ "$line" == export\ PATH=* || "$line" == export\ __MISE_ORIG_PATH=* ]] && continue
          print -r -- "$line"
        done <<< "$raw"
      } >| "$tmp" || return 1
      command mv -f -- "$tmp" "$file" || { command rm -f -- "$tmp"; return 1 }
    fi
    source "$file"
  }
  _zsh_mise_activate_cached || eval "$(command mise activate zsh)"
  unfunction _zsh_mise_activate_cached
fi

if (( $+commands[direnv] )); then
  _zsh_cached_init direnv_hook direnv hook zsh || eval "$(command direnv hook zsh)"
fi
