# ~/.config/zsh/lib/core.zsh —— 选项、历史、目录栈、键位与 widget。

# ── 工具 init 缓存：按二进制 mtime 失效，升级后自动重建 ──
# 用法：_zsh_cached_init <缓存名> <生成命令...>；成功则 source 缓存，失败返回非零。
_zsh_cached_init() {
  local name="$1" bin
  shift
  bin="${commands[$1]:-}"
  [[ -n "$bin" ]] || return 1
  local dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"
  local file="$dir/$name.zsh"
  [[ -d "$dir" ]] || command mkdir -p "$dir"

  local key="$bin $*"
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    local -a st
    zstat -A st +mtime -- "$bin" 2>/dev/null && key+=" $st[1]"
  fi

  local head=
  [[ -r "$file" ]] && IFS= read -r head < "$file"
  if [[ "$head" != "# $key" ]]; then
    local tmp="$file.$$"
    if "$@" >|"$tmp" 2>/dev/null; then
      { print -r -- "# $key"; command cat -- "$tmp"; } >|"$file"
    else
      command rm -f -- "$tmp"
      return 1
    fi
    command rm -f -- "$tmp"
  fi
  source "$file"
}

# ── 历史 ──
: "${XDG_STATE_HOME:=$HOME/.local/state}"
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

# ── 目录栈：Alt+1~9 跳到 dirs -v 的第 N 项（不是 digit-argument）──
for i in {1..9}; do
  eval "dirs_jump_$i() { BUFFER='cd +$i'; zle accept-line }"
  zle -N "dirs_jump_$i"
  bindkey "^[${i}" "dirs_jump_$i"
done
unset i

# ── 编辑器基础键位 ──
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

# ── 历史搜索：Ctrl+P/Ctrl+N 前缀匹配 ──
bindkey '^P' history-beginning-search-backward
bindkey '^N' history-beginning-search-forward

# ── Ctrl+X Ctrl+F：用 Television 选文件并打开 ──
edit_file_widget() {
  local file
  file=$(command tv files) || return
  [[ -n "$file" ]] && BUFFER="${EDITOR:-nvim} ${(q)file}" && zle accept-line
}
zle -N edit_file_widget
bindkey '^X^F' edit_file_widget

# ── Ctrl+X Ctrl+R：重新加载 zsh 配置 ──
reload_zsh_widget() {
  BUFFER="exec zsh -l"
  zle accept-line
}
zle -N reload_zsh_widget
bindkey '^X^R' reload_zsh_widget

# ── Alt+Enter：在新行执行当前命令（保留当前行）──
bindkey '^[^M' accept-and-hold

# ── Ctrl+X Ctrl+C：复制当前命令到剪贴板 ──
copy_cmd_widget() {
  print -rn -- "$BUFFER" | pbcopy
  zle -M "已复制到剪贴板：$BUFFER"
}
zle -N copy_cmd_widget
bindkey '^X^C' copy_cmd_widget

# ── Ctrl+X Ctrl+V：粘贴剪贴板 ──
paste_cmd_widget() {
  LBUFFER+=$(pbpaste)
}
zle -N paste_cmd_widget
bindkey '^X^V' paste_cmd_widget
