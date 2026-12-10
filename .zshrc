# ~/.config/zsh/.zshrc —— 仅交互式 shell 读取。环境变量全部由 .zshenv 负责。
[[ -o interactive ]] || return 0 2>/dev/null
[[ -n ${ZSH_VERSION-} ]] || return 0 2>/dev/null

# zsh-autosuggestions 前置变量（须在 zinit 加载前设置）
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=245'
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# ── 1. zinit ──
typeset -gA ZINIT
# -C 跳过 compaudit 的 fpath 目录权限审计（本机 fpath 只有 Homebrew 和自己目录）
ZINIT[COMPINIT_OPTS]="-C"
ZINIT[ZCOMPDUMP_PATH]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zcompdump"
[[ -d "${ZINIT[ZCOMPDUMP_PATH]:h}" ]] || mkdir -p "${ZINIT[ZCOMPDUMP_PATH]:h}"
zinit_src="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"
[[ -r "$zinit_src" ]] || { print -u2 "zinit 未安装：$zinit_src"; return 1 }
source "$zinit_src"
unset zinit_src

# ── 2. hooks：首个 prompt 后一次性加载 ──
# 不用 zinit 的 null 假插件：Turbo 会把 cwd 短暂切到插件目录，
# 有的终端拿 cwd 当标签标题，就会显示成 .../zinit/plugins/xxx。
_zsh_load_hooks() {
  add-zsh-hook -d precmd _zsh_load_hooks
  source "$ZDOTDIR/lib/hooks.zsh"
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_load_hooks

# ── 3. 核心选项、历史、键位 ──
source "$ZDOTDIR/lib/core.zsh"

# ── 4. 补全系统 ──
source "$ZDOTDIR/lib/completion.zsh"

# ── 5. Turbo 插件加载（abbr 缩写通过 atload 回调定义）──
source "$ZDOTDIR/lib/plugins.zsh"

# ── 6. 工具集成（各自内部按命令存在性与交互性守卫）──
source "$ZDOTDIR/lib/tools.zsh"

# ── 7. 个人函数（优先于 lib/tools.zsh 中的同名定义）──
source "$ZDOTDIR/functions.zsh"

# ── 8. starship：init 走缓存，缺 starship 则保持默认提示符 ──
if (( $+commands[starship] )); then
  _zsh_cached_init starship starship init zsh --print-full-init \
    || eval "$(starship init zsh --print-full-init)"
fi

# ── 9. 标签标题：每个 prompt 上报一次 cwd（OSC 2），不支持的终端会忽略 ──
_zsh_set_title() { print -Pn -- '\e]2;%~\a' }
autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_set_title
