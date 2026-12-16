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
zinit_src="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"
if [[ -r "$zinit_src" ]]; then
  source "$zinit_src"
else
  print -u2 "zinit 未安装：$zinit_src（跳过插件与 zinit 补全）"
fi
unset zinit_src

# ── hooks ──
# 首个 prompt 后一次性加载；不用 zinit null 插件是为避开 Turbo 的 cwd 闪烁。
_zsh_load_hooks() {
  add-zsh-hook -d precmd _zsh_load_hooks
  source "$ZDOTDIR/lib/hooks.zsh"
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_load_hooks

# ── 模块加载 ──
source "$ZDOTDIR/lib/core.zsh"

# NO_GLOBAL_RCS 跳过 /etc/zshrc_$TERM_PROGRAM；补回当前终端集成
# （如 Apple Terminal 的 OSC 7 与会话恢复）。
if [[ -n ${TERM_PROGRAM:-} && ${TERM_PROGRAM:-} != */* && -r "/etc/zshrc_$TERM_PROGRAM" ]]; then
  source "/etc/zshrc_$TERM_PROGRAM"
fi

source "$ZDOTDIR/lib/completion.zsh"
if (( $+functions[zinit] )); then
  source "$ZDOTDIR/lib/plugins.zsh"
fi
source "$ZDOTDIR/lib/tools.zsh"
source "$ZDOTDIR/functions.zsh"

# ── 提示符与标题 ──
if (( $+commands[starship] )); then
  _zsh_cached_init starship starship init zsh --print-full-init \
    || eval "$(starship init zsh --print-full-init)"
fi

_zsh_set_title() { print -Pn -- '\e]2;%~\a' }
add-zsh-hook precmd _zsh_set_title
