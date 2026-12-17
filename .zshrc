# ~/.config/zsh/.zshrc —— 仅交互式 shell 读取。
[[ -o interactive ]] || return 0 2>/dev/null
[[ -n ${ZSH_VERSION-} ]] || return 0 2>/dev/null

# ZSH_PROFILE=1 时加载 zprof，供 `ZSH_PROFILE=1 zsh -i -c zprof` 分析启动耗时。
[[ -n ${ZSH_PROFILE:-} ]] && zmodload zsh/zprof

# 旧登录 shell 被 /etc/zprofile 重排后重放（新 shell 由 .zshenv 的 NO_GLOBAL_RCS 避免）。
if (( ! $+functions[_zsh_path_reset] )); then
  source "${ZDOTDIR:-$HOME/.config/zsh}/.zshenv"
fi
_zsh_path_reset

# ── zsh-autosuggestions ──
# 前置变量须在 zinit 加载前设置。
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=245'
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# ── zinit ──
typeset -gA ZINIT
# -C 跳过 compaudit 的 fpath 权限审计（本机 fpath 仅 Homebrew 与自己目录）
ZINIT[COMPINIT_OPTS]="-C"
ZINIT[ZCOMPDUMP_PATH]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zcompdump"
[[ -d "${ZINIT[ZCOMPDUMP_PATH]:h}" ]] || command mkdir -p "${ZINIT[ZCOMPDUMP_PATH]:h}"
source "${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"

# ── 模块加载 ──
# hooks（mise / direnv）由 plugins.zsh 的 Turbo null 插件在首 prompt 后加载。
source "$ZDOTDIR/lib/core.zsh"

# NO_GLOBAL_RCS 跳过 /etc/zshrc_$TERM_PROGRAM；补回当前终端集成（OSC 7 与会话恢复）。
# 该脚本把会话状态写到 ${ZDOTDIR}/.zsh_sessions；临时把 ZDOTDIR 指向 state 目录，
# 让运行时状态落在数据目录而非配置仓库。
if [[ -n ${TERM_PROGRAM:-} && ${TERM_PROGRAM:-} != */* && -r "/etc/zshrc_$TERM_PROGRAM" ]]; then
  _zsh_real_zd="$ZDOTDIR"
  ZDOTDIR="$XDG_STATE_HOME/zsh"
  source "/etc/zshrc_$TERM_PROGRAM"
  ZDOTDIR="$_zsh_real_zd"
  unset _zsh_real_zd
fi

source "$ZDOTDIR/lib/completion.zsh"
source "$ZDOTDIR/lib/plugins.zsh"
source "$ZDOTDIR/lib/tools.zsh"
source "$ZDOTDIR/functions.zsh"

# ── 提示符与标题 ──
_zsh_cached_init starship starship init zsh --print-full-init \
  || eval "$(starship init zsh --print-full-init)"

_zsh_set_title() { print -Pn -- '\e]2;%~\a' }
add-zsh-hook precmd _zsh_set_title
