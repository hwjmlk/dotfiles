# ~/.config/zsh/.zshrc
# 仅交互式 shell 读取：模块化加载 lib/ 目录下的配置片段。
#
# 环境变量（PATH / fpath / EDITOR / local.zsh 等）全部由 .zshenv 负责，
# 本文件不再碰任何登录环境 —— 因此登录与非登录交互 shell 的行为完全一致。

# 非交互场景（脚本手动 source 本文件）直接退出
[[ -o interactive ]] || return 0 2>/dev/null
[[ -n ${ZSH_VERSION-} ]] || return 0 2>/dev/null

# ── 1. p10k instant prompt（必须在任何输出之前，最早加载）──
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# 插件前置变量（需在 zinit 加载前设置）
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=245'
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# ── 2. zinit 引导 ──
typeset -gA ZINIT
ZINIT[ZCOMPDUMP_PATH]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zcompdump"
[[ -d "${ZINIT[ZCOMPDUMP_PATH]:h}" ]] || mkdir -p "${ZINIT[ZCOMPDUMP_PATH]:h}"
zinit_src="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"
[[ -r "$zinit_src" ]] || { print -u2 "zinit 未安装：$zinit_src"; return 1 }
source "$zinit_src"
unset zinit_src

# ── 3. hooks 延迟加载（Turbo，首个 prompt 后执行，不占启动耗时）──
zinit ice wait'0' lucid atload'source "$ZDOTDIR/lib/hooks.zsh"'
zinit light zdharma-continuum/null

# ── 4. 核心选项、历史、键位 ──
source "$ZDOTDIR/lib/core.zsh"

# ── 5. 补全系统 ──
source "$ZDOTDIR/lib/completion.zsh"

# ── 6. Turbo 插件加载（abbr 缩写通过 atload 回调定义）──
source "$ZDOTDIR/lib/plugins.zsh"

# ── 7. 工具集成（各自内部按命令存在性与交互性守卫）──
source "$ZDOTDIR/lib/tools.zsh"

# ── 8. 个人函数（最后加载，优先级最高）──
source "$ZDOTDIR/functions.zsh"

# ── 9. p10k 主题 ──
[[ -r "$ZDOTDIR/.p10k.zsh" ]] && source "$ZDOTDIR/.p10k.zsh"
