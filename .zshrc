# ~/.config/zsh/.zshrc
# 仅交互式 shell 读取：模块化加载 lib/ 目录下的配置片段。
#
# 环境变量（PATH / fpath / EDITOR / local.zsh 等）全部由 .zshenv 负责，
# 本文件不再碰任何登录环境 —— 因此登录与非登录交互 shell 的行为完全一致。

# 非交互场景（脚本手动 source 本文件）直接退出
[[ -o interactive ]] || return 0 2>/dev/null
[[ -n ${ZSH_VERSION-} ]] || return 0 2>/dev/null

# ── 1. p10k instant prompt（必须在任何输出之前，最早加载）──
source "$ZDOTDIR/lib/prompt.zsh"

# ── 2. 外部命令 hook（mise activate / direnv）──
# 必须在 instant prompt 之后：这两者会产生子进程，且需保证前置零输出。
source "$ZDOTDIR/lib/hooks.zsh"

# ── 3. zinit 引导 ──
typeset -gA ZINIT
ZINIT[ZCOMPDUMP_PATH]="${XDG_CACHE_HOME:-$HOME/.cache}/zinit/zcompdump"
[[ -d "${ZINIT[ZCOMPDUMP_PATH]:h}" ]] || mkdir -p "${ZINIT[ZCOMPDUMP_PATH]:h}"
zinit_src="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/bin/zinit.zsh"
[[ -r "$zinit_src" ]] || { print -u2 "zinit 未安装：$zinit_src"; return 1 }
source "$zinit_src"
unset zinit_src

# ── 4. 核心选项与历史 ──
source "$ZDOTDIR/lib/core.zsh"

# ── 5. 补全系统 ──
source "$ZDOTDIR/lib/completion.zsh"

# ── 6. 通用键位与 widget ──
source "$ZDOTDIR/lib/keybindings.zsh"

# ── 7. Turbo 插件加载（abbr 缩写通过 atload 回调定义）──
source "$ZDOTDIR/lib/plugins.zsh"

# ── 8. 工具集成（各自内部按命令存在性与交互性守卫）──
for tool in zoxide tv lazygit zellij; do
  [[ -r "$ZDOTDIR/lib/tools/$tool.zsh" ]] && source "$ZDOTDIR/lib/tools/$tool.zsh"
done

# ── 9. 个人函数（最后加载，优先级最高）──
source "$ZDOTDIR/functions.zsh"

# ── 10. p10k 主题 ──
[[ -r "$ZDOTDIR/.p10k.zsh" ]] && source "$ZDOTDIR/.p10k.zsh"
