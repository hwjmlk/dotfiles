# ~/.config/zsh/lib/ysu-abbr.zsh —— 让 YSU 提示可用的 abbr；但用缩写本身时不提示。
# abbr 在 ZLE 层就把命令行改写完了，preexec 只能看到改写后的结果，所以要在
# abbr-expand-line 里记下"这行来自哪个缩写"。该函数靠调用者作用域的 reply 传结果，
# 包装时必须保留这个语义（不能 local reply）。
# 本文件由 zsh-abbr 的 atload 加载：记录要尽早装，且早于 YSU 加载，
# 所以提醒部分只在 ysu_message 已存在时执行。

(( $+functions[abbr-expand-line] )) || return 0

# ── 记录：本行由哪个缩写展开而来 ──
functions[_ysu_abbr_expand_orig]=$functions[abbr-expand-line]
abbr-expand-line() {
  local _ysu_linput="$1" _ysu_rc
  _ysu_abbr_expand_orig "$@"
  _ysu_rc=$?
  (( _ysu_rc == 0 )) && _ysu_abbr_from="$_ysu_linput"
  return $_ysu_rc
}

# ── 判断：要不要提醒 ──
_ysu_abbr_preexec() {
  local typed="$1" from="$_ysu_abbr_from"
  _ysu_abbr_from=

  # 这行本来就是缩写展开出来的 → 用户已经用了缩写，不提醒
  if [[ -n "$from" ]]; then
    local word="${from[(w)-1]}"
    local expansion="${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)word}]}"
    [[ -n "$expansion" && ( "$typed" == "$expansion" || "$typed" == "$expansion "* ) ]] && return
  fi

  # 否则找「展开式是这条命令的前缀、且确实比缩写长」里最长的那个
  local key value best="" best_len=0
  for key in "${(@k)ABBR_REGULAR_SESSION_ABBREVIATIONS}"; do
    key="${(Q)key}"
    value="${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)key}]}"
    (( ${#value} > ${#key} )) || continue
    [[ "$typed" == "$value" || "$typed" == "$value "* ]] || continue
    [[ ${YSU_IGNORED_ALIASES[(r)$key]} == "$key" ]] && continue
    (( ${#value} > best_len )) && { best="$key"; best_len=${#value}; }
  done

  [[ -n "$best" ]] || return
  (( $+functions[ysu_message] )) || return
  ysu_message "abbr" "${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)best}]}" "$best"
  (( $+functions[_check_ysu_hardcore] )) && _check_ysu_hardcore "$best"
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec _ysu_abbr_preexec
