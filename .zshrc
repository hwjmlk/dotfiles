# ~/.config/zsh/.zshrc —— 仅交互式 shell 读取。
[[ -o interactive ]] || return 0 2>/dev/null
[[ -n ${ZSH_VERSION-} ]] || return 0 2>/dev/null

# ZSH_PROFILE=1 时加载 zprof，供 `ZSH_PROFILE=1 zsh -i -c zprof` 分析启动耗时。
[[ -n ${ZSH_PROFILE:-} ]] && zmodload zsh/zprof

# 兜底：正常流程 .zshenv 已执行；若被外部集成绕过则补一次（其内部已调用 _zsh_path_reset）。
if (( ! $+functions[_zsh_path_reset] )); then
  source "${ZDOTDIR:-$HOME/.config/zsh}/.zshenv"
fi

# ── init 缓存（必须最先加载，completion / tools / starship 均依赖）──
source "$ZSH_CONF_DIR/lib/init-cache.zsh"
source "$ZSH_CONF_DIR/lib/core.zsh"

# NO_GLOBAL_RCS 跳过 /etc/zshrc_$TERM_PROGRAM；用局部 ZDOTDIR 把会话状态重定向到 state 目录。
if [[ -n ${TERM_PROGRAM:-} && ${TERM_PROGRAM:-} != */* && -r "/etc/zshrc_$TERM_PROGRAM" ]]; then
  () {
    local ZDOTDIR="$XDG_STATE_HOME/zsh"
    [[ -d "$ZDOTDIR" ]] || command mkdir -p "$ZDOTDIR"
    source "/etc/zshrc_$TERM_PROGRAM"
  }
fi

# ── zsh-autosuggestions 前置变量（须在插件加载前设置）──
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=245'
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# ── zinit ──
typeset -gA ZINIT
# -C 跳过 compaudit 目录权限扫描（实测无告警文件，可省 ~13ms）；
# dump 新鲜度由 completion.zsh 的 zstat 目录 mtime 检查保证（过期即删 dump 强制重建）。
ZINIT[COMPINIT_OPTS]="-C"
ZINIT[ZCOMPDUMP_PATH]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zcompdump"
# polaris 为 zinit 自建二进制前缀，当前未使用；指到缓存目录避免空的 polaris/bin 被插入 PATH 首位。
ZINIT[ZPFX]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zpfx"
_zsh_ensure_private_dir "${ZINIT[ZCOMPDUMP_PATH]:h}" 2>/dev/null || true
if [[ -r "${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh" ]]; then
  source "${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"
fi
_zsh_path_reset

# ── 模块加载（线性顺序）──
source "$ZSH_CONF_DIR/lib/completion.zsh"
source "$ZSH_CONF_DIR/lib/plugins.zsh"
# mise 同步加载：保证 zsh -i -c 与首 prompt 时 JAVA_HOME 等环境均已就绪。
source "$ZSH_CONF_DIR/lib/env-hooks.zsh"
source "$ZSH_CONF_DIR/lib/tools.zsh"
source "$ZSH_CONF_DIR/functions.zsh"

# ── 提示符与标题 ──
if (( $+commands[starship] )); then
  _zsh_cached_init starship starship init zsh --print-full-init \
    || eval "$(starship init zsh --print-full-init)"
fi

# 本机密钥：仅交互 shell 加载（终端内子进程可继承），非交互 zsh 脚本不携带。
# 加载前校验权限：group/other 有任何权限位则拒绝加载，避免文件被改宽后静默泄漏。
_zsh_load_secrets() {
  local file="$XDG_CONFIG_HOME/zsh-secrets/secrets.zsh" mode=() ok=1
  [[ -r "$file" ]] || return 0
  if zmodload -F zsh/stat b:zstat 2>/dev/null &&
    zstat -A mode +mode -- "$file" 2>/dev/null &&
    (( mode[1] & 8#077 )); then
    print -u2 -r -- "警告：$file 权限过宽（应为 600），已跳过加载；请执行 chmod 600"
    ok=0
  fi
  (( ok )) || return 0
  source "$file"
  # 哨兵变量：供 smoke 判断「secrets 已加载」而不硬编码任何具体密钥名；不导出，值不含密钥本身。
  _ZSH_SECRETS_LOADED=1
}
_zsh_load_secrets
unfunction _zsh_load_secrets

_zsh_set_title() { print -Pn -- '\e]2;%~\a' }
add-zsh-hook precmd _zsh_set_title
