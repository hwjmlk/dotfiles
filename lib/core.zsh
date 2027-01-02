# ~/.config/zsh/lib/core.zsh —— 核心选项、历史、NO_GLOBAL_RCS 补偿与通用键位 widget。

# ── 历史 ──
: "${XDG_STATE_HOME:=$HOME/.local/state}"
_zsh_ensure_private_dir "$XDG_STATE_HOME/zsh" 2>/dev/null || true
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=100000
SAVEHIST=$HISTSIZE
setopt APPEND_HISTORY EXTENDED_HISTORY HIST_FCNTL_LOCK
# SAVE_NO_DUPS：写盘时去重，保留历史文件中已有条目。
setopt HIST_SAVE_NO_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt SHARE_HISTORY INTERACTIVE_COMMENTS
unsetopt CORRECT CORRECT_ALL

# ── 选项 ──
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT PUSHD_MINUS
setopt EXTENDED_GLOB
unsetopt BEEP FLOW_CONTROL

# NO_GLOBAL_RCS 跳过 /etc/zshrc：补回 disable log（否则遮蔽 /usr/bin/log）与 COMBINING_CHARS。
disable log
setopt COMBINING_CHARS

# ── 键位 ──
# EDITOR 含 "vi" 时 zsh 会切到 vi keymap，使 ^A/^E 变成 self-insert；显式重置为 emacs。
bindkey -e

# Alt+1~9 跳到目录栈第 N 项（对应 `dirs -v` 的编号，0 为当前目录）。
# 注意：上面 setopt 了 PUSHD_MINUS，+ 与 - 语义互换，所以这里必须用 `cd -N`；
# 用 `cd +N` 会从栈底方向取，导致 Alt+1 跳到最旧目录且编号错位。
for _zsh_i in {1..9}; do
  eval "dirs_jump_$_zsh_i() { BUFFER='cd -$_zsh_i'; zle accept-line }"
  zle -N "dirs_jump_$_zsh_i"
  bindkey "^[${_zsh_i}" "dirs_jump_$_zsh_i"
done
unset _zsh_i

autoload -Uz add-zsh-hook
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey -M main '^X^E' edit-command-line

bindkey '^[.' insert-last-word
bindkey '^[b' backward-word
bindkey '^[f' forward-word

# terminfo 覆盖不同终端的 Home/End/Delete 序列（NO_GLOBAL_RCS 跳过了 /etc/zshrc 的这部分）。
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
[[ -n ${terminfo[khome]:-} ]] && bindkey -- "${terminfo[khome]}" beginning-of-line
[[ -n ${terminfo[kend]:-} ]] && bindkey -- "${terminfo[kend]}" end-of-line
[[ -n ${terminfo[kdch1]:-} ]] && bindkey -- "${terminfo[kdch1]}" delete-char

bindkey '^X^X' exchange-point-and-mark

# 前缀历史搜索：^P/^N 与 ↑/↓ 保持一致（补回 /etc/zshrc 被跳过的上下键搜索语义）。
bindkey '^P' history-beginning-search-backward
bindkey '^N' history-beginning-search-forward
bindkey '^[[A' history-beginning-search-backward
bindkey '^[[B' history-beginning-search-forward
[[ -n ${terminfo[kcuu1]:-} ]] && bindkey -- "${terminfo[kcuu1]}" history-beginning-search-backward
[[ -n ${terminfo[kcud1]:-} ]] && bindkey -- "${terminfo[kcud1]}" history-beginning-search-forward

# ── widget ──
# 内部：用 Television 选文件，输出所选路径（供 widget 与 functions.zsh 的 vf 复用）。
_zsh_tv_pick_file() { command tv files }

# Ctrl+X Ctrl+F：选文件并打开。
_zsh_widget_edit_file() {
  local file
  file=$(_zsh_tv_pick_file) || return
  [[ -n "$file" ]] && BUFFER="${EDITOR:-nvim} ${(q)file}" && zle accept-line
}
zle -N _zsh_widget_edit_file
bindkey '^X^F' _zsh_widget_edit_file

# Ctrl+X Ctrl+R：重载配置。
_zsh_widget_reload() {
  BUFFER="exec zsh"
  zle accept-line
}
zle -N _zsh_widget_reload
bindkey '^X^R' _zsh_widget_reload

bindkey '^[^M' accept-and-hold

# Ctrl+X Ctrl+C：复制当前命令。
_zsh_widget_copy_cmd() {
  print -rn -- "$BUFFER" | pbcopy
  zle -M "已复制到剪贴板：$BUFFER"
}
zle -N _zsh_widget_copy_cmd
bindkey '^X^C' _zsh_widget_copy_cmd

# Ctrl+X Ctrl+V：粘贴剪贴板。
_zsh_widget_paste_cmd() {
  LBUFFER+=$(pbpaste)
}
zle -N _zsh_widget_paste_cmd
bindkey '^X^V' _zsh_widget_paste_cmd
