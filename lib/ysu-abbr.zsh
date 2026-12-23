# ~/.config/zsh/lib/ysu-abbr.zsh —— 让 YSU 识别 abbr，同时避免用缩写时自指提醒。
# abbr 在 ZLE 层就改写命令行，preexec 只能看到改写后的结果，
# 所以包装 abbr-expand-line 记住来源。
# 该函数靠调用者作用域的 reply 传结果，包装时必须保留（不能 local reply）。
(( $+functions[abbr-expand-line] )) || return 0
# 包装只做一次：重复 source 时 abbr-expand-line 已是 wrapper，再包会自引用递归。
(( $+functions[_ysu_abbr_expand_orig] )) || {
  functions[_ysu_abbr_expand_orig]=$functions[abbr-expand-line]
  abbr-expand-line() {
    local _ysu_linput="$1" _ysu_rc
    _ysu_abbr_expand_orig "$@"
    _ysu_rc=$?
    (( _ysu_rc == 0 )) && _ysu_abbr_from="$_ysu_linput"
    return $_ysu_rc
  }
}

# 判断是否应该提示更短缩写。读取 abbr.zsh 预存的普通键值数组，避免每次 preexec 的 qqq 编解码。
# 自指判断用 ${(z)from} 词法分词匹配缩写是否作为独立词出现，兼容 `gs --ignored` 这类“缩写后带参数”的输入。
_ysu_abbr_preexec() {
  emulate -L zsh
  local typed="$1" from="${_ysu_abbr_from:-}"
  _ysu_abbr_from=

  if [[ -n "$from" ]]; then
    local -a from_words=( ${(z)from} )
    local k word expansion
    for (( k = 1; k <= ${#_ZSH_ABBR_KEYS}; ++k )); do
      word="${_ZSH_ABBR_KEYS[k]}"
      (( ${from_words[(I)$word]} )) || continue
      expansion="${_ZSH_ABBR_VALUES[k]}"
      [[ -n "$expansion" && ( "$typed" == "$expansion" || "$typed" == "$expansion "* ) ]] && return
    done
  fi

  local i key value best="" best_len=0 best_value=""
  for (( i = 1; i <= ${#_ZSH_ABBR_VALUES}; ++i )); do
    value="${_ZSH_ABBR_VALUES[i]}"
    key="${_ZSH_ABBR_KEYS[i]}"
    (( ${#value} > ${#key} )) || continue
    [[ "$typed" == "$value" || "$typed" == "$value "* ]] || continue
    [[ ${YSU_IGNORED_ALIASES[(r)$key]} == "$key" ]] && continue
    (( ${#value} > best_len )) && { best="$key"; best_value="$value"; best_len=${#value}; }
  done

  [[ -n "$best" ]] || return
  (( $+functions[ysu_message] )) || return
  ysu_message "abbr" "$best_value" "$best"
  (( $+functions[_check_ysu_hardcore] )) && _check_ysu_hardcore "$best"
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec _ysu_abbr_preexec
