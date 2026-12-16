# ~/.config/zsh/lib/core.zsh —— 核心选项、历史、键位与基础 widget。

# ── init 缓存 ──
# 按二进制 mtime 缓存外部命令的 init 输出，升级后自动重建。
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
    if { print -r -- "# $key"; "$@"; } >|"$tmp" 2>/dev/null; then
      command mv -f -- "$tmp" "$file" || { command rm -f -- "$tmp"; return 1 }
    else
      command rm -f -- "$tmp"
      return 1
    fi
  fi
  source "$file"
}

# ── 历史 ──
: "${XDG_STATE_HOME:=$HOME/.local/state}"
[[ -d "$XDG_STATE_HOME/zsh" ]] || command mkdir -p "$XDG_STATE_HOME/zsh"
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=100000
SAVEHIST=100000
setopt APPEND_HISTORY EXTENDED_HISTORY HIST_FCNTL_LOCK
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt SHARE_HISTORY INTERACTIVE_COMMENTS
unsetopt CORRECT CORRECT_ALL

# ── 选项 ──
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT PUSHD_MINUS
setopt EXTENDED_GLOB MULTIOS
unsetopt BEEP FLOW_CONTROL

# NO_GLOBAL_RCS 跳过 /etc/zshrc：补回 disable log（否则遮蔽 /usr/bin/log）与 COMBINING_CHARS。
disable log
setopt COMBINING_CHARS

# ── 键位 ──
# EDITOR 含 "vi" 时 zsh 会切到 vi keymap，使 ^A/^E 变成 self-insert；显式重置为 emacs。
bindkey -e

# Alt+1~9 跳到目录栈而非 digit-argument。
for _zsh_i in {1..9}; do
  eval "dirs_jump_$_zsh_i() { BUFFER='cd +$_zsh_i'; zle accept-line }"
  zle -N "dirs_jump_$_zsh_i"
  bindkey "^[${_zsh_i}" "dirs_jump_$_zsh_i"
done
unset _zsh_i

autoload -Uz edit-command-line
zle -N edit-command-line
bindkey -M main '^X^E' edit-command-line

bindkey '^[.' insert-last-word
bindkey '^[b' backward-word
bindkey '^[f' forward-word

# terminfo 覆盖不同终端的 Home/End 序列。
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
[[ -n ${terminfo[khome]:-} ]] && bindkey -- "${terminfo[khome]}" beginning-of-line
[[ -n ${terminfo[kend]:-} ]] && bindkey -- "${terminfo[kend]}" end-of-line

bindkey '^X^X' exchange-point-and-mark

bindkey '^P' history-beginning-search-backward
bindkey '^N' history-beginning-search-forward

# ── widget ──
# Ctrl+X Ctrl+F：选文件并打开。
edit_file_widget() {
  (( $+commands[tv] )) || { zle -M '未安装 tv'; return 1 }
  local file
  file=$(command tv files) || return
  [[ -n "$file" ]] && BUFFER="${EDITOR:-nvim} ${(q)file}" && zle accept-line
}
zle -N edit_file_widget
bindkey '^X^F' edit_file_widget

# Ctrl+X Ctrl+R：重载配置。
reload_zsh_widget() {
  BUFFER="exec zsh"
  zle accept-line
}
zle -N reload_zsh_widget
bindkey '^X^R' reload_zsh_widget

bindkey '^[^M' accept-and-hold

# Ctrl+X Ctrl+C：复制当前命令。
copy_cmd_widget() {
  print -rn -- "$BUFFER" | pbcopy
  zle -M "已复制到剪贴板：$BUFFER"
}
zle -N copy_cmd_widget
bindkey '^X^C' copy_cmd_widget

# Ctrl+X Ctrl+V：粘贴剪贴板。
paste_cmd_widget() {
  LBUFFER+=$(pbpaste)
}
zle -N paste_cmd_widget
bindkey '^X^V' paste_cmd_widget
