# ~/.config/zsh/.zshenv —— 所有 zsh 进程（含脚本、非交互）的环境入口。
# 硬约束：零外部命令、零输出、幂等（path/fpath 用 typeset -gU 去重）。
[[ -n ${ZSH_VERSION:-} ]] || return 0 2>/dev/null || exit 0

# XDG
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export ZDOTDIR="${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}"

# 编辑器与语言
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-$EDITOR}"
export SUDO_EDITOR="${SUDO_EDITOR:-$EDITOR}"
export BROWSER="${BROWSER:-open}"
export LANG="${LANG:-en_US.UTF-8}"
export LESS="${LESS:--g -i -M -R -S -w -X -z-4}"

# 工具的 XDG 落点
export NODE_REPL_HISTORY="$XDG_STATE_HOME/node_repl_history"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export LESSHISTFILE="$XDG_STATE_HOME/lesshst"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"

# Homebrew / mise
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ASK=1
export HOMEBREW_NO_ENV_HINTS=1
export MISE_YES=1

# PATH：放这里而不是 .zprofile，脚本与非交互 shell 同样需要。
# 末尾系统目录是兜底：继承 PATH 为空时（env -i、cron、launchd）不至于基础命令全丢。
typeset -gU path
path=(
  $HOME/.local/bin
  $XDG_DATA_HOME/mise/shims
  /opt/homebrew/{bin,sbin}
  $path
  /usr/local/bin
  /usr/bin
  /bin
  /usr/sbin
  /sbin
)

# fpath 不会被导出，子进程无法继承，必须每个进程自己设
typeset -gU fpath
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

# 本机私有配置。约束：不得产生任何输出。
[[ -r "$ZDOTDIR/local.zsh" ]] && source "$ZDOTDIR/local.zsh"
