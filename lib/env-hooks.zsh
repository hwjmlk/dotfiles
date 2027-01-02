# ~/.config/zsh/lib/env-hooks.zsh —— mise 集成（同步加载）。
# 不走 Turbo wait'0' 的原因：
#   1) zinit Turbo 任务在 `zsh -i -c` 下不会派发，导致 JAVA_HOME 等 mise env 缺失；
#   2) 同步加载后首 prompt 与用户第一行命令即可拿到完整环境。
# 非交互 shell 已由 .zshenv 的 mise shims 提供基础运行时，此处仅处理交互 shell。

# 剔除 mise activate 输出中的 PATH / __MISE_ORIG_PATH 快照行，避免跨会话覆盖当前 PATH。
_zsh_strip_mise_path() {
  while IFS= read -r line; do
    [[ "$line" == export\ PATH=* || "$line" == export\ __MISE_ORIG_PATH=* ]] || print -r -- "$line"
  done
}

# 缓存不可写/失效时走同一条过滤路径，避免降级时重新引入 PATH 快照。
_zsh_mise_activate_filtered() {
  local raw
  raw=$(command mise activate zsh) || return 1
  eval "$(print -r -- "$raw" | _zsh_strip_mise_path)"
}

[[ -o interactive ]] || return 0

if (( $+commands[mise] )); then
  # 复用 _zsh_cached_init 统一缓存；缓存内保留的 _mise_hook --force 会基于当前真实 PATH
  # 注入 JAVA_HOME 与工具 bin 目录。
  _ZSH_INIT_CACHE_FILTER=_zsh_strip_mise_path \
    _zsh_cached_init mise_activate mise activate zsh || _zsh_mise_activate_filtered
  unset _ZSH_INIT_CACHE_FILTER
  unfunction _zsh_strip_mise_path _zsh_mise_activate_filtered
fi
