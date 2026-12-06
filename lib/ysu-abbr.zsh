# ~/.config/zsh/lib/ysu-abbr.zsh
# 让 zsh-you-should-use 能检测 zsh-abbr 的会话缩写。
#
# 背景：YSU 的 _check_aliases 只遍历 zsh 内置 ${aliases} 哈希表，
# 而本配置的全部缩写都是 zsh-abbr session abbreviations，
# 存放在 zsh-abbr 自己的 ABBR_REGULAR_SESSION_ABBREVIATIONS 里，
# 两个数据源完全独立 —— 不修补时 YSU 永远检测不到任何缩写、零提醒。
#
# 修复方式：在 YSU 加载完成后包装 _check_aliases，
# 先查原生 alias，再把 zsh-abbr 缩写表合并进匹配逻辑，去重后走原有 ysu_message。
# 不改 YSU 插件源码，升级插件不会被覆盖。
#
# 由 lib/plugins.zsh 在 zsh-you-should-use 的 atload 回调里 source。

# 仅在 YSU 与 zsh-abbr 都已加载时启用；否则保持原生行为
(( $+functions[_check_aliases] )) || return 0
(( $+functions[abbr] )) || return 0

# 备份 YSU 原生实现
functions[_ysu_orig_check_aliases]=$functions[_check_aliases]

# 包装：先走原生 alias 匹配，再补一遍 abbr 缩写匹配
_check_aliases() {
  local typed="$1"
  local expanded="${2:-$1}"

  # 原生逻辑：处理传统 alias
  _ysu_orig_check_aliases "$typed" "$expanded"

  # sudo 命令跳过（与原生逻辑一致）
  [[ "$typed" = "sudo "* ]] && return

  # 再查 zsh-abbr 会话缩写表
  # 注意：zsh-abbr 对键和值都做了 ${(qqq)} 编码存储，
  # 遍历时键是编码后的形式（所以能取到值），值取出来带引号 —— 两者都需 ${(Q)} 解引用。
  local key value best_match="" best_match_value=""
  local -a found
  found=()
  for key in "${(@k)ABBR_REGULAR_SESSION_ABBREVIATIONS}"; do
    value="${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[$key]}"
    key="${(Q)key}"

    # 跳过已忽略项
    if [[ ${YSU_IGNORED_ALIASES[(r)$key]} == "$key" ]]; then
      continue
    fi

    if [[ "$expanded" = "$value" || "$expanded" = "$value "* ]]; then
      # 缩写必须比完整命令短才有价值
      if (( ${#value} > ${#key} )); then
        found+="$key"
        if (( ${#value} > ${#best_match_value} )); then
          best_match="$key"
          best_match_value="$value"
        elif (( ${#value} == ${#best_match_value} && ${#key} < ${#best_match} )); then
          best_match="$key"
          best_match_value="$value"
        fi
      fi
    fi
  done

  # 用户已经输入了缩写本身，无需提醒
  if [[ "$typed" = "$best_match" || "$typed" = "$best_match "* ]]; then
    return
  fi

  if [[ -n "$best_match" ]]; then
    ysu_message "alias" "$best_match_value" "$best_match"
    (( $+functions[_check_ysu_hardcore] )) && _check_ysu_hardcore "$best_match"
  fi
}
