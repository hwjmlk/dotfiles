#!/usr/bin/env zsh
# Smoke 测试：验证核心功能正常。
#
# 用法：
#   ZDOTDIR=~/.config/zsh zsh test/smoke.zsh
#
# 设计要点：
#   · 环境类断言（PATH/fpath/EDITOR）必须用干净环境起真实 shell 验证，
#     否则测不出「登录与非登录 shell 行为不一致」这类缺陷。
#   · 工具缺失只 WARN 不 FAIL —— 配置对这些工具都是条件加载的，缺了也能正常工作。
#   · abbr 是 Turbo 延迟加载的，需要真 PTY + 首个提示符才能验证。

set -eu

ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/.zshenv"

pass=0; fail=0; warn=0
# 注意：不能用 (( pass++ )) —— pass 为 0 时表达式值为 0，返回非零状态，
# 在 set -e 下会直接终止脚本。统一用赋值形式。
ok()   { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad()  { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }
warns(){ print -r -- "[WARN] $1"; warn=$(( warn + 1 )) }
check(){ if eval "$2"; then ok "$1"; else bad "$1"; fi }

print -r -- "[Smoke] 测试开始…"

# ── 1. ZDOTDIR 与 XDG ──
check "ZDOTDIR 指向配置仓库" '[[ "$ZDOTDIR" == */zsh ]]'
check "XDG 四个目录均已设置" '[[ -n $XDG_CONFIG_HOME && -n $XDG_DATA_HOME && -n $XDG_STATE_HOME && -n $XDG_CACHE_HOME ]]'

# ── 2. 关键文件存在 ──
for f in .zshenv .zshrc .p10k.zsh functions.zsh gitignore.template \
         lib/core.zsh lib/completion.zsh lib/plugins.zsh \
         lib/abbr.zsh lib/hooks.zsh lib/tools.zsh lib/ysu-abbr.zsh; do
  check "文件存在：$f" "[[ -r \"\$ZDOTDIR/$f\" ]]"
done
check "已无 .zprofile（登录环境已并入 .zshenv）" '[[ ! -e "$ZDOTDIR/.zprofile" ]]'
check "已无 aliases.zsh（已改名 functions.zsh）" '[[ ! -e "$ZDOTDIR/aliases.zsh" ]]'
check "已无 lib/tools/ 目录（已合并为 lib/tools.zsh）" '[[ ! -d "$ZDOTDIR/lib/tools" ]]'
check "已无 lib/prompt.zsh（已并入 .zshrc）" '[[ ! -e "$ZDOTDIR/lib/prompt.zsh" ]]'
check "已无 lib/keybindings.zsh（已并入 lib/core.zsh）" '[[ ! -e "$ZDOTDIR/lib/keybindings.zsh" ]]'

# ── 3. 全部 zsh 文件语法正确 ──
for f in "$ZDOTDIR"/.zshenv "$ZDOTDIR"/.zshrc "$ZDOTDIR"/functions.zsh \
         "$ZDOTDIR"/lib/*.zsh; do
  if ! zsh -n "$f" 2>/dev/null; then bad "语法错误：${f:t}"; fi
done
ok "全部 zsh 文件语法检查完成"

# ── 4. 环境在三种 shell 中一致（核心回归防护）──
# 曾经的缺陷：非登录交互 shell 完全丢失 PATH/fpath/EDITOR/mise hook。
probe='print -r -- "P|${EDITOR:-UNSET}|$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)|$([[ -n ${fpath[(r)/opt/homebrew/share/zsh/site-functions]} ]] && print Y || print N)"'
for mode in "非交互" "非登录交互" "登录交互"; do
  case $mode in
    非交互)     out=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" /bin/zsh -c "$probe" 2>/dev/null) ;;
    非登录交互) out=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i -c "$probe" 2>/dev/null) ;;
    登录交互)   out=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -l -i -c "$probe" 2>/dev/null) ;;
  esac
  if [[ "$out" == "P|nvim|Y|Y" ]]; then
    ok "$mode shell：EDITOR/PATH/fpath 均正确"
  else
    bad "$mode shell 环境异常 → ${out:-无输出}"
  fi
done

# ── 5. mise / direnv hook 在交互 shell 中生效 ──
hookprobe='print -r -- "H|${#chpwd_functions[(I)*mise*]}|${#chpwd_functions[(I)*direnv*]}"'
hout=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i -c "$hookprobe" 2>/dev/null || true)
if [[ "$hout" == H\|1\|* ]]; then
  ok "mise chpwd hook 已注册（恰好 1 个）"
else
  bad "mise hook 异常 → ${hout:-无输出}"
fi

# zoxide 只应初始化一次（曾经有 3 个钩子）
zout=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i -c \
  'print -r -- "Z|${#chpwd_functions[(I)*zoxide*]}"' 2>/dev/null || true)
if [[ "$zout" == "Z|1" ]]; then
  ok "zoxide 只初始化一次"
else
  bad "zoxide 重复初始化 → ${zout:-无输出}"
fi

# ── 6. 关键函数已加载 ──
source "$ZDOTDIR/functions.zsh"
for fn in take y ginit gnew gprune-local gacp gfix vf bak extract compress psk pk meminfo diskinfo up; do
  (( $+functions[$fn] )) || bad "缺少函数：$fn"
done
ok "functions.zsh 关键函数检查完成"

# ── 7. functions.zsh 不应再定义任何 alias（归属约定）──
if grep -qE '^[[:space:]]*alias ' "$ZDOTDIR/functions.zsh"; then
  bad "functions.zsh 中仍存在 alias 定义（应全部归 lib/abbr.zsh）"
else
  ok "functions.zsh 无 alias 定义（单一归属）"
fi

# ── 8. Alt+1~9 目录栈 widget ──
wout=$(env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i -c \
  'print -r -- "W|$(bindkey "^[1" 2>/dev/null)"' 2>/dev/null || true)
if [[ "$wout" == *dirs_jump_1* ]]; then
  ok "Alt+1 绑定到 dirs_jump_1（真实目录栈跳转）"
else
  bad "Alt+1 未绑定到目录栈 widget → ${wout:-无输出}"
fi

# ── 9. abbr 已注册（需真 PTY + 首个提示符触发 Turbo）──
# 关键回归防护：zsh-abbr v6 的 _abbr:util_check_command 会静默拒绝与已存在命令同名的缩写，
# 不加 force 时 ls / cat / cc / grep / find / diff / du / top / ps / fd 全部丢失且无报错。
# 这里专门断言这几个「与系统命令同名」的缩写必须存在。
# 注意键名经过 ${(qqq)} 引用，查找必须写成 ABBR[...${(qqq)n}]，直接写 ABBR[ls] 永远查不到。
if (( $+commands[script] )); then
  abbr_probe='local n miss=(); for n in ls cat cc gs vfn; do [[ -n ${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)n}]} ]] || miss+=($n); done; print -r -- "A|${#ABBR_REGULAR_SESSION_ABBREVIATIONS}|${miss:-NONE}"'
  aout=$( { sleep 2; print -r -- "$abbr_probe"; sleep 0.6; print -r -- 'exit'; } \
    | script -q /dev/null env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i 2>&1 \
    | tr -d '\r' | grep -oE 'A\|[0-9]+\|[A-Za-z ]*' | tail -1 )
  if [[ "$aout" == A\|*\|NONE ]]; then
    ok "abbr 已注册且与系统命令同名的缩写（ls/cat/cc）及关键缩写（gs/vfn）均生效 → $aout"
  elif [[ "$aout" == A\|* ]]; then
    bad "以下缩写被 zsh-abbr 丢弃（缺 ABBR_FORCE）→ $aout"
  else
    bad "abbr 未注册（Turbo 延迟加载失效）→ ${aout:-无输出}"
  fi
else
  warns "无 script 命令，跳过 abbr 的 PTY 验证"
fi

# ── 10. 工具链存在性（缺失只 WARN：配置均为条件加载）──
for cmd in nvim git brew mise zoxide fzf bat eza carapace rg fd delta dust \
           yazi zellij lazygit btop procs httpie jq yq uv direnv shfmt tv; do
  (( $+commands[$cmd] )) || warns "工具未安装：$cmd（相关缩写/函数会自动跳过）"
done
ok "工具链检查完成"

# ── 汇总 ──
print -r -- ""
print -r -- "通过 $pass · 失败 $fail · 警告 $warn"
if (( fail > 0 )); then
  print -u2 -r -- "[FAIL] Smoke 测试未通过"
  exit 1
fi
print -r -- "[OK] 所有 Smoke 测试通过！"
