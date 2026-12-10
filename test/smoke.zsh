#!/usr/bin/env zsh
# Smoke 测试。用法：ZDOTDIR=~/.config/zsh zsh test/smoke.zsh
# 约定：环境断言用干净环境起真 shell；工具缺失只 WARN；abbr 需要真 PTY 与首个提示符。

set -eu

ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/.zshenv"

pass=0 fail=0 warn=0
# 不用 (( pass++ ))：pass 为 0 时返回非零，set -e 会直接终止。
ok()    { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad()   { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }
warns() { print -r -- "[WARN] $1"; warn=$(( warn + 1 )) }

# 在干净环境里起一个 zsh 跑一段代码：clean_zsh <模式> <代码>
clean_zsh() {
  local flags=$1 code=$2
  env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color \
    /bin/zsh ${=flags} -c "$code" 2>/dev/null
}

print -r -- "[Smoke] 测试开始…"

# ── 1. 基础环境 ──
env_bad=0
[[ "$ZDOTDIR" == */zsh ]] || { bad "ZDOTDIR 未指向配置仓库：$ZDOTDIR"; env_bad=1; }
[[ -n $XDG_CONFIG_HOME && -n $XDG_DATA_HOME && -n $XDG_STATE_HOME && -n $XDG_CACHE_HOME ]] ||
  { bad "XDG 目录未设置完整"; env_bad=1; }
(( env_bad )) || ok "ZDOTDIR 与 XDG 目录已设置"

# ── 2. 仓库文件（存在 / 旧文件已删 / 语法）──
files=(.zshenv .zshrc starship.toml functions.zsh gitignore.template
  lib/core.zsh lib/completion.zsh lib/plugins.zsh lib/abbr.zsh
  lib/hooks.zsh lib/tools.zsh lib/ysu-abbr.zsh)
missing=()
for f in $files; do [[ -r "$ZDOTDIR/$f" ]] || missing+=("$f"); done
if (( $#missing )); then bad "缺少文件：${(j:, :)missing}"; else ok "关键文件齐全（${#files} 个）"; fi

stale=(.zprofile aliases.zsh .p10k.zsh lib/tools lib/prompt.zsh lib/keybindings.zsh)
leftover=()
for f in $stale; do [[ -e "$ZDOTDIR/$f" ]] && leftover+=("$f"); done
if (( $#leftover )); then bad "旧文件未清理：${(j:, :)leftover}"; else ok "旧文件确已删除（${#stale} 项）"; fi

syntax=()
for f in "$ZDOTDIR"/.zshenv "$ZDOTDIR"/.zshrc "$ZDOTDIR"/functions.zsh "$ZDOTDIR"/lib/*.zsh; do
  zsh -n "$f" 2>/dev/null || syntax+=("${f:t}")
done
if (( $#syntax )); then bad "语法错误：${(j:, :)syntax}"; else ok "全部 zsh 文件语法正确"; fi

# ── 3. 家目录入口与配置软链 ──
link_bad=0
[[ -L "$HOME/.zshenv" && "$HOME/.zshenv" -ef "$ZDOTDIR/.zshenv" ]] ||
  { bad "家目录 .zshenv 未软链到仓库（ZDOTDIR 交接依赖它）"; link_bad=1; }
if [[ -e "$HOME/.zshrc" ]]; then
  [[ -L "$HOME/.zshrc" && "$HOME/.zshrc" -ef "$ZDOTDIR/.zshrc" ]] ||
    { bad "家目录 .zshrc 存在但不是指向仓库的软链"; link_bad=1; }
else
  warns "家目录 .zshrc 缺失（不影响 ZDOTDIR 加载；重跑 install.sh 可恢复）"
fi
[[ -L "$HOME/.config/starship.toml" && "$HOME/.config/starship.toml" -ef "$ZDOTDIR/starship.toml" ]] ||
  warns "$HOME/.config/starship.toml 未软链到仓库（重跑 install.sh 可创建）"
(( link_bad )) || ok "家目录软链检查完成"

# ── 4. 三种 shell 的环境一致 ──
probe='print -r -- "P|${EDITOR:-UNSET}|$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)|$([[ -n ${fpath[(r)/opt/homebrew/share/zsh/site-functions]} ]] && print Y || print N)"'
for mode in "非交互: " "非登录交互:-i" "登录交互:-l -i"; do
  name=${mode%%:*}
  out=$(clean_zsh "${mode#*:}" "$probe")
  if [[ "$out" == "P|nvim|Y|Y" ]]; then
    ok "$name shell：EDITOR/PATH/fpath 均正确"
  else
    bad "$name shell 环境异常 → ${out:-无输出}"
  fi
done

# ── 5. 交互 shell 状态：hooks、提示符、标题、目录栈键位（一次 spawn）──
stateprobe='print -r -- "S|${#chpwd_functions[(I)*mise*]}|${#chpwd_functions[(I)*direnv*]}|${#chpwd_functions[(I)*zoxide*]}|${STARSHIP_SHELL:-NONE}|${+functions[prompt_starship_precmd]}|${#precmd_functions[(I)_zsh_set_title]}|$(bindkey "^[1" 2>/dev/null)"'
IFS='|' read -r _ s_mise s_direnv s_zoxide s_shell s_prompt s_title s_alt <<<"$(clean_zsh -i "$stateprobe")"
state_bad=0
[[ "$s_mise" == 1 ]] || { bad "mise chpwd hook 数量异常（$s_mise）"; state_bad=1; }
[[ "$s_direnv" -ge 1 ]] || { bad "direnv chpwd hook 未注册"; state_bad=1; }
[[ "$s_zoxide" == 1 ]] || { bad "zoxide 初始化次数异常（$s_zoxide，应为 1）"; state_bad=1; }
[[ "$s_shell" == zsh && "$s_prompt" == 1 ]] || { bad "starship 未接管提示符（shell=$s_shell prompt=$s_prompt）"; state_bad=1; }
[[ "$s_title" == 1 ]] || { bad "标签标题 precmd 钩子未注册"; state_bad=1; }
[[ "$s_alt" == *dirs_jump_1* ]] || { bad "Alt+1 未绑定 dirs_jump_1 → ${s_alt:-空}"; state_bad=1; }
(( state_bad )) || ok "交互 shell：hooks / 提示符 / 标题 / Alt+1 均正常"

cachedir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"
if [[ -r "$cachedir/starship.zsh" && -r "$cachedir/zoxide.zsh" && -r "$cachedir/tv.zsh" ]]; then
  ok "工具 init 缓存已生成（starship/zoxide/tv）"
else
  warns "工具 init 缓存未生成（首次启动后会自动建立）"
fi

# ── 6. 解析与函数 ──
if (( $+commands[starship] )); then
  STARSHIP_CONFIG="$ZDOTDIR/starship.toml" starship prompt >/dev/null 2>&1 ||
    bad "starship.toml 解析失败（starship prompt 返回非零）"
  ok "starship.toml 可被解析"
else
  warns "未安装 starship，跳过配置解析检查"
fi

source "$ZDOTDIR/functions.zsh"
fn_missing=()
for fn in take y ginit gnew gprune-local gacp gfix vf bak extract compress psk pk meminfo diskinfo up; do
  (( $+functions[$fn] )) || fn_missing+=("$fn")
done
if (( $#fn_missing )); then bad "缺少函数：${(j:, :)fn_missing}"; else ok "functions.zsh 关键函数齐全"; fi

if grep -qE '^[[:space:]]*alias ' "$ZDOTDIR/functions.zsh"; then
  bad "functions.zsh 中出现 alias（应全部归 lib/abbr.zsh）"
else
  ok "functions.zsh 无 alias 定义"
fi

# ── 7. abbr（真 PTY + 首个提示符）──
# 与系统命令同名的缩写（ls/cat/cc）缺 ABBR_FORCE 会被静默丢弃；
# 键名经过 ${(qqq)} 编码，查找必须写成 ABBR[...${(qqq)n}]。
if (( $+commands[script] )); then
  abbr_probe='miss=(); for n in ls cat cc gs vfn; do [[ -n ${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)n}]} ]] || miss+=($n); done; print -r -- "A|${#ABBR_REGULAR_SESSION_ABBREVIATIONS}|${miss:-NONE}"'
  aout=$( { sleep 2; print -r -- "$abbr_probe"; sleep 0.6; print -r -- 'exit'; } |
    script -q /dev/null env -i HOME="$HOME" PATH="/usr/bin:/bin" TERM=xterm-256color /bin/zsh -i 2>&1 |
    tr -d '\r' | grep -oE 'A\|[0-9]+\|[A-Za-z ]*' | tail -1)
  if [[ "$aout" == A\|*\|NONE ]]; then
    ok "abbr 已注册，同名于系统命令及关键缩写均生效（$aout）"
  elif [[ "$aout" == A\|* ]]; then
    bad "以下缩写被丢弃（缺 ABBR_FORCE）：$aout"
  else
    bad "abbr 未注册（Turbo 延迟加载失效）→ ${aout:-无输出}"
  fi
else
  warns "无 script 命令，跳过 abbr 的 PTY 验证"
fi

# ── 8. 工具链（缺失只 WARN）──
tools_missing=()
for cmd in nvim git brew mise zoxide starship fzf bat eza carapace rg fd delta dust \
  yazi zellij lazygit btop procs xh jq yq uv direnv shfmt tv; do
  (( $+commands[$cmd] )) || tools_missing+=("$cmd")
done
if (( $#tools_missing )); then warns "工具未安装（相关缩写/函数会自动跳过）：${(j:, :)tools_missing}"; fi
ok "工具链检查完成"

# ── 汇总 ──
print -r -- ""
print -r -- "通过 $pass · 失败 $fail · 警告 $warn"
if (( fail > 0 )); then
  print -u2 -r -- "[FAIL] Smoke 测试未通过"
  exit 1
fi
print -r -- "[OK] 所有 Smoke 测试通过！"
