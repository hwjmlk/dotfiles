# ~/.config/zsh/lib/ysu-abbr.zsh —— 让 YSU 识别 abbr，同时避免用缩写时自指提醒。
# abbr 在 ZLE 层就改写命令行，preexec 只能看到改写后的结果，
# 所以包装 abbr-expand-line 记录本次展开的缩写键（累计数组，支持一行多次展开）。
# 该函数靠调用者作用域的关联数组 reply 传结果，包装时必须保留（不能 local reply）。
(( $+functions[abbr-expand-line] )) || return 0
# 包装只做一次：重复 source 时 abbr-expand-line 已是 wrapper，再包会自引用递归。
(( $+functions[_ysu_abbr_expand_orig] )) || {
  functions[_ysu_abbr_expand_orig]=$functions[abbr-expand-line]
  abbr-expand-line() {
    local _ysu_rc
    _ysu_abbr_expand_orig "$@"
    _ysu_rc=$?
    # 真实调用方（abbr-expand-and-accept 等）里 reply 是 `local -A`，${(t)reply} 为 association-local，
    # 故必须用 association* 匹配；只匹配 association 会漏掉真实交互路径。
    if (( _ysu_rc == 0 )) && [[ ${(t)reply} == association* && -n ${reply[abbreviation]:-} ]]; then
      typeset -ga _ysu_abbr_keys
      _ysu_abbr_keys+=("${reply[abbreviation]}")
    fi
    return $_ysu_rc
  }
}

# 预构建 值→缩写键列表 反向索引：preexec 时对 typed 逐词去尾查表（O(词数)），避免每次遍历全表。
# 降噪：跳过 1 字符缩写（如 g→git 会在手敲 git 时频繁提醒），只收录 >=2 字符且确实省字符的缩写。
typeset -gA _ZSH_ABBR_BY_VALUE=()
() {
  emulate -L zsh
  local k v
  for k in "${(k)_ZSH_ABBR_MAP[@]}"; do
    (( ${#k} >= 2 )) || continue
    v="${_ZSH_ABBR_MAP[$k]}"
    (( ${#v} > ${#k} )) || continue
    _ZSH_ABBR_BY_VALUE[$v]+="${_ZSH_ABBR_BY_VALUE[$v]:+ }$k"
  done
}

# 本次已用缩写展开的命令是否正是用户敲的命令（相同或后接参数）——是则无需自指提醒。
_ysu_abbr_used_keys_cover() {
  emulate -L zsh
  local typed="$1" k v
  shift
  for k in "$@"; do
    v="${_ZSH_ABBR_MAP[$k]:-}"
    [[ -n "$v" && ( "$typed" == "$v" || "$typed" == "$v "* ) ]] && return 0
  done
  return 1
}

# 在 typed 的逐词前缀中查找最省字符的缩写，结果写入 $reply：(匹配值 缩写键)；无匹配返回 1。
_ysu_abbr_find_best() {
  emulate -L zsh
  local probe="$1" best="" best_value="" k
  while [[ -n "$probe" ]]; do
    # 值均不含方括号；probe 含 ] 时不可能命中，跳过下标查表以免解析歧义。
    if [[ "$probe" != *']'* && -n ${_ZSH_ABBR_BY_VALUE[$probe]:-} ]]; then
      for k in ${=_ZSH_ABBR_BY_VALUE[$probe]}; do
        [[ ${YSU_IGNORED_ALIASES[(r)$k]} == "$k" ]] && continue
        if [[ -z "$best" || ${#k} -lt ${#best} ]]; then
          best="$k"
          best_value="$probe"
        fi
      done
      [[ -n "$best" ]] && break
    fi
    [[ "$probe" == *' '* ]] || break
    probe="${probe% *}"
  done
  [[ -n "$best" ]] || return 1
  reply=("$best_value" "$best")
}

# preexec：先消费本次展开键（自指则静默），否则查表提示更短缩写。
_ysu_abbr_preexec() {
  emulate -L zsh
  local typed="$1" best_value best
  local -a used_keys=("${_ysu_abbr_keys[@]}")
  _ysu_abbr_keys=()

  (( ${#used_keys} )) && _ysu_abbr_used_keys_cover "$typed" "${used_keys[@]}" && return
  _ysu_abbr_find_best "$typed" || return
  best_value="${reply[1]}"
  best="${reply[2]}"
  (( $+functions[ysu_message] )) || return
  ysu_message "abbr" "$best_value" "$best"
  (( $+functions[_check_ysu_hardcore] )) && _check_ysu_hardcore "$best"
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec _ysu_abbr_preexec
