# ~/.config/zsh/.zshenv —— 所有 zsh 进程的环境入口。
# 硬约束：零外部命令、零输出、幂等。
[[ -n ${ZSH_VERSION:-} ]] || return 0 2>/dev/null || exit 0

# 阻止 macOS /etc/zprofile 的 path_helper 重排 PATH；副作用是跳过 /etc/zshrc，
# 需要的行为在 lib/core.zsh 与 .zshrc 补回。
setopt NO_GLOBAL_RCS

# ── XDG ──
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export ZDOTDIR="${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}"
export STARSHIP_CONFIG="$ZDOTDIR/starship.toml"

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
# 定义成函数以便 .zshrc 在旧登录 shell 被 path_helper 重排后重放；末尾系统目录兜底空 PATH，
# 并过滤空/相对项（避免当前目录进入 PATH）。
_zsh_path_reset() {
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
  path=(${path:#[^/]*})
}
_zsh_path_reset

# ── fpath ──
# fpath 不会被导出，子进程无法继承，必须每个进程自设。
typeset -gU fpath
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

# ── 本机私有配置 ──
# 加载时不得产生输出。
[[ -r "$ZDOTDIR/local.zsh" ]] && source "$ZDOTDIR/local.zsh"
