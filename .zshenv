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

# ── 编辑器与语言 ──
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-$EDITOR}"
export SUDO_EDITOR="${SUDO_EDITOR:-$EDITOR}"
export BROWSER="${BROWSER:-open}"
export LANG="${LANG:-en_US.UTF-8}"
export LESS="${LESS:--F -g -i -M -R -S -w -X -z-4}"
# moor：-quit-if-one-screen 一屏直出，-no-clear-on-exit 退出不清屏
export PAGER="${PAGER:-moor}"
export MANPAGER="${MANPAGER:-moor}"
export MOOR="${MOOR:--quit-if-one-screen -no-clear-on-exit}"
# bat 的交互分页也走 moor（bat --paging=never 不受影响）
export BAT_PAGER="${BAT_PAGER:-moor}"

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

# ── PATH ──
# 定义成函数以便 .zshrc 在插件改动 PATH 后重放。规则：
# 本机/mise/Homebrew 优先 → 外部传入的真实存在绝对目录（排除 zinit polaris）→ 系统目录兜底；去重保首次。
_zsh_path_reset() {
  emulate -L zsh
  local -a merged
  local p
  merged=(
    "$HOME/.local/bin"
    "$XDG_DATA_HOME/mise/shims"
    /opt/homebrew/bin
    /opt/homebrew/sbin
  )
  for p in "${path[@]}"; do
    [[ "$p" == /* && -d "$p" && "$p" != */polaris/* ]] && merged+=("$p")
  done
  merged+=(/usr/local/bin /usr/bin /bin /usr/sbin /sbin)
  typeset -gU path
  path=("${merged[@]}")
}
_zsh_path_reset

# ── fpath ──
# fpath 不会被导出，子进程无法继承，必须每个进程自设。
typeset -gU fpath
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

# ── 本机私有非敏感配置 ──
# 密钥不放在此处（本文件会被所有非交互子 shell 读取），改由 .zshrc 交互层加载。
[[ -r "$ZSH_CONF_DIR/local.zsh" ]] && source "$ZSH_CONF_DIR/local.zsh"
