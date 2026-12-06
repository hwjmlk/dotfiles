# ~/.config/zsh/.zshenv
# 所有 zsh 进程（含脚本、非交互、子进程）最先读取的唯一环境入口。
#
# 硬约束（违反任一条都会造成难查的故障）：
#   1. 零外部命令 —— 每次 zsh 进程启动都会读本文件，任何 fork 都会拖慢脚本。
#   2. 零输出     —— 输出会破坏管道语义，并让 p10k instant prompt 报错。
#   3. 幂等       —— 可能被重复 source（登录 shell + 手动 source），path/fpath 均用 typeset -gU 去重。
#
# 需要外部命令的 hook（mise activate、direnv）不在这里，见 lib/hooks.zsh（仅交互式 shell 加载）。

# 允许被 bash 误 source 时安全退出
[[ -n ${ZSH_VERSION:-} ]] || return 0 2>/dev/null || exit 0

# ── XDG 基准目录 ──
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export ZDOTDIR="${ZDOTDIR:-$XDG_CONFIG_HOME/zsh}"

# ── 编辑器与语言 ──
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-$EDITOR}"
export SUDO_EDITOR="${SUDO_EDITOR:-$EDITOR}"
export BROWSER="${BROWSER:-open}"
export LANG="${LANG:-en_US.UTF-8}"
export LESS="${LESS:--g -i -M -R -S -w -X -z-4}"

# ── 工具的 XDG 落点（避免各工具往 $HOME 堆散装文件）──
export NODE_REPL_HISTORY="$XDG_STATE_HOME/node_repl_history"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export LESSHISTFILE="$XDG_STATE_HOME/lesshst"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"

# ── Homebrew / mise 行为 ──
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ASK=1
export HOMEBREW_NO_ENV_HINTS=1
export MISE_YES=1

# ── PATH（typeset -gU 保证重复 source 不累积）──
# 放在 .zshenv 而非 .zprofile：脚本与非交互 zsh 同样需要 Homebrew 与 mise shims。
# 末尾追加系统目录作为兜底：继承的 PATH 为空时（env -i、cron、launchd 最小环境）
# 若不补齐，会出现 sort/grep 等基础命令全部 command not found 的故障。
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

# ── fpath：Homebrew 提供的补全脚本 ──
# 同样放 .zshenv：fpath 不会被导出，子 shell 无法继承，必须每个进程自己设。
typeset -gU fpath
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)

# ── 本机私有配置（密钥、额外 PATH、实验开关）──
# 放 .zshenv 而非 .zshrc：脚本与子进程同样需要这些变量。
# 约束：local.zsh 不得产生任何输出（会破坏 instant prompt 与管道）。
[[ -r "$ZDOTDIR/local.zsh" ]] && source "$ZDOTDIR/local.zsh"
