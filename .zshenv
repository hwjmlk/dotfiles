# ~/.config/zsh/.zshenv —— 所有 zsh 进程的环境入口（家目录 ~/.zshenv 软链到此处）。
# 硬约束：纯 zsh 内建、零外部命令、零输出、幂等。
[[ -n ${ZSH_VERSION:-} ]] || return 0 2>/dev/null || exit 0

# 阻止 macOS /etc/zprofile 的 path_helper 重排 PATH；副作用是跳过 /etc/zshrc，
# 需要的行为在 lib/core.zsh 与 .zshrc 补回。
setopt NO_GLOBAL_RCS

# ── XDG 与仓库路径 ──
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# 仓库真实路径由本文件位置解析（:A 解析软链），不盲信外部传入的 ZDOTDIR。
# 注意：zsh 启动时 ${(%):%x} 可能含字面 "~"（如 ~/.zshenv），而 :A 不展开前导 ~，须先替换为 $HOME。
_zsh_env_self="${(%):-%x}"
export ZSH_CONF_DIR="${${_zsh_env_self/#\~/$HOME}:A:h}"
unset _zsh_env_self
export ZDOTDIR="$ZSH_CONF_DIR"
export STARSHIP_CONFIG="$ZSH_CONF_DIR/starship.toml"

# ── 语言与通用工具 ──
export BROWSER="${BROWSER:-open}"
export LANG="${LANG:-en_US.UTF-8}"
export LESS="${LESS:--F -g -i -M -R -S -w -X -z-4}"

# ── 工具 XDG 落点 ──
export NODE_REPL_HISTORY="$XDG_STATE_HOME/node_repl_history"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export LESSHISTFILE="$XDG_STATE_HOME/lesshst"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"

# ── Homebrew / mise ──
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ASK=1
export HOMEBREW_NO_ENV_HINTS=1
export MISE_YES=1
# 本仓库的全局配置经软链位于 $ZSH_CONF_DIR/mise/config.toml，mise 按规范化路径判定为项目配置，
# 会忽略其中的 [settings.github] credential_command（「non-global config」警告）。
# 显式把仓库内的全局配置声明为全局配置源，使 credential_command 生效并消除警告；
# 仓库路径以 $ZSH_CONF_DIR 为准，不盲信外部传入的 ZDOTDIR。仅当未显式设置时才设，尊重外部覆盖。
export MISE_GLOBAL_CONFIG_FILE="${MISE_GLOBAL_CONFIG_FILE:-$ZSH_CONF_DIR/mise/config.toml}"

# ── PATH ──
# 定义成函数以便 .zshrc 在插件改动 PATH 后重放。规则（保序清洗）：
# 空 PATH 时按 seed 顺序兜底；非空时继承与 local.zsh 的条目保持原顺序
# （仅过滤非绝对路径、不存在的目录与 zinit polaris），再把缺失的基础/系统目录追加到末尾
# （不前置，避免最小 PATH 下 /usr/local/bin、/usr/sbin 等反超已有的 /opt/homebrew/bin）→ typeset -gU 去重保首次。
# 保序很关键：local.zsh 里 path=(dir $path) 前置的目录（如 ~/.kiri/bin）必须保持优先，
# 不能被降级到 /opt/homebrew/bin 之后。
_zsh_path_reset() {
  emulate -L zsh
  local -a seed keep=()
  local p
  seed=(
    "$HOME/.local/bin"
    "$XDG_DATA_HOME/mise/shims"
    /opt/homebrew/bin
    /opt/homebrew/sbin
    /usr/local/bin
    /usr/bin
    /bin
    /usr/sbin
    /sbin
  )
  for p in "${path[@]}"; do
    [[ "$p" == /* && -d "$p" && "$p" != */polaris/* ]] && keep+=("$p")
  done
  for p in "${seed[@]}"; do
    [[ -d "$p" ]] || continue
    (( ${keep[(Ie)$p]} )) || keep+=("$p")
  done
  typeset -gU path
  path=("${keep[@]}")
}
_zsh_path_reset

# ── fpath ──
# fpath 不会被导出，子进程无法继承，必须每个进程自设。
typeset -gU fpath
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

# ── 本机私有非敏感配置 ──
# 密钥不放在此处（本文件会被所有非交互子 shell 读取），改由 .zshrc 交互层加载。
# 用 if 而非 `[[ -r ]] && source`：local.zsh 不存在时整条 && 返回 1，会在 `set -e` 的调用方触发退出。
if [[ -r "$ZSH_CONF_DIR/local.zsh" ]]; then
  source "$ZSH_CONF_DIR/local.zsh"
fi

# ── 编辑器与分页器（PATH/local.zsh 确定后再按可用性回退）──
if [[ -z ${EDITOR:-} ]]; then
  if (( $+commands[nvim] )); then
    export EDITOR=nvim
  elif (( $+commands[vim] )); then
    export EDITOR=vim
  else
    export EDITOR=vi
  fi
fi
export VISUAL="${VISUAL:-$EDITOR}"
export SUDO_EDITOR="${SUDO_EDITOR:-$EDITOR}"
if [[ -z ${PAGER:-} ]]; then
  if (( $+commands[moor] )); then
    export PAGER=moor
  else
    export PAGER=less
  fi
fi
export MANPAGER="${MANPAGER:-$PAGER}"
export BAT_PAGER="${BAT_PAGER:-$PAGER}"
# moor：-quit-if-one-screen 一屏直出，-no-clear-on-exit 退出不清屏
if [[ -z ${MOOR:-} ]] && (( $+commands[moor] )); then
  export MOOR='-quit-if-one-screen -no-clear-on-exit'
fi
