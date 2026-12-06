# ~/.config/zsh/lib/core.zsh
# 核心选项、历史、目录栈、基础键位
# 由 .zshrc source（prompt.zsh 之后）

# ── 历史配置 ──
: "${XDG_STATE_HOME:=$HOME/.local/state}"
# 加目录存在守卫：避免每次启动都 fork 一次 mkdir
[[ -d "$XDG_STATE_HOME/zsh" ]] || command mkdir -p "$XDG_STATE_HOME/zsh"
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=100000
SAVEHIST=100000
setopt APPEND_HISTORY EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY INTERACTIVE_COMMENTS
unsetopt CORRECT CORRECT_ALL

# ── 通用选项 ──
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT PUSHD_MINUS
setopt EXTENDED_GLOB MULTIOS
unsetopt BEEP FLOW_CONTROL

# ── 目录栈快捷键：Alt+1~9 跳到 dirs -v 的第 N 项 ──
# 注意：不能绑到 digit-argument —— 那是「把下一个数字当重复次数」，与目录栈无关。
# 配合 setopt AUTO_PUSHD，使用 cd +N 语义（+0 为当前目录，+1 为上一个）。
for i in {1..9}; do
  eval "dirs_jump_$i() { BUFFER='cd +$i'; zle accept-line }"
  zle -N "dirs_jump_$i"
  bindkey "^[${i}" "dirs_jump_$i"
done
unset i

# ── 编辑器基础键位 ──
# Ctrl+X Ctrl+E：在编辑器中编辑当前命令行
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey -M main '^X^E' edit-command-line

# Alt+.：插入上一命令最后一个参数
bindkey '^[.' insert-last-word

# Alt+b / Alt+f：单词后退/前进
bindkey '^[b' backward-word
bindkey '^[f' forward-word

# Home / End：行首/行尾
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line

# Ctrl+X Ctrl+X：交换光标与标记
bindkey '^X^X' exchange-point-and-mark