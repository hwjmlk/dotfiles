#!/usr/bin/env zsh
# 配置冒烟测试：ZDOTDIR=$PWD zsh test/smoke.zsh

set -eu

ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/.zshenv"

pass=0 fail=0
# 不用 (( pass++ ))：pass 为 0 时返回非零，set -e 会直接终止。
ok()  { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad() { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }

# 测试使用独立临时目录，避免读写真实数据与缓存。
tmp_base="${TMPDIR:-/tmp}"
ftmp=$(mktemp -d "${tmp_base%/}/zsh-smoke.XXXXXX")
tcache=$(mktemp -d "${tmp_base%/}/zsh-smoke-cache.XXXXXX")
trap 'command rm -rf -- "$ftmp" "$tcache"' EXIT

# 在干净环境里启动 zsh 执行代码，缓存指向测试目录。
clean_zsh() {
  local flags=$1 code=$2
  env -i HOME="$HOME" ZDOTDIR="$ZDOTDIR" XDG_CACHE_HOME="$tcache" \
    PATH="$PATH" TERM=xterm-256color \
    /bin/zsh ${=flags} -c "$code" 2>/dev/null
}

print -r -- "[Smoke] 测试开始…"

# ── 基础环境 ──
env_bad=0
[[ "$ZDOTDIR" == */zsh ]] || { bad "ZDOTDIR 未指向配置仓库：$ZDOTDIR"; env_bad=1; }
[[ -n $XDG_CONFIG_HOME && -n $XDG_DATA_HOME && -n $XDG_STATE_HOME && -n $XDG_CACHE_HOME ]] ||
  { bad "XDG 目录未设置完整"; env_bad=1; }
(( env_bad )) || ok "ZDOTDIR 与 XDG 目录已设置"

# 验证 .zshenv 在空 PATH 下也能零外部命令完成兜底（cron/launchd/env -i 场景）
empty_env=$(env -i HOME="$HOME" ZDOTDIR="$ZDOTDIR" XDG_CACHE_HOME="$tcache" PATH="" /bin/zsh -c \
  'print -r -- "${EDITOR:-UNSET}|$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)"' 2>&1)
if [[ "$empty_env" == 'nvim|Y' ]]; then
  ok ".zshenv 在空 PATH 下仍能完成环境兜底"
else
  bad ".zshenv 空 PATH 环境异常 → ${empty_env:-无输出}"
fi

startup_stderr=$(env -i HOME="$HOME" ZDOTDIR="$ZDOTDIR" XDG_CACHE_HOME="$tcache" \
  PATH="$PATH" TERM=xterm-256color /bin/zsh -i -c exit 2>&1)
if [[ -z "$startup_stderr" ]]; then
  ok "交互启动无 stderr 输出"
else
  bad "交互启动有输出 → $startup_stderr"
fi

# ── 仓库文件与语法 ──
files=(.zshenv .zshrc starship.toml functions.zsh gitignore.template
  lib/core.zsh lib/completion.zsh lib/plugins.zsh lib/abbr.zsh
  lib/hooks.zsh lib/tools.zsh lib/ysu-abbr.zsh)
missing=()
for f in $files; do [[ -r "$ZDOTDIR/$f" ]] || missing+=("$f"); done
if (( $#missing )); then
  bad "缺少文件：${(j:, :)missing}"
else
  ok "关键文件齐全（${#files} 个）"
fi

stale=(.zprofile aliases.zsh .p10k.zsh lib/tools lib/prompt.zsh lib/keybindings.zsh)
leftover=()
for f in $stale; do [[ -e "$ZDOTDIR/$f" ]] && leftover+=("$f"); done
if (( $#leftover )); then
  bad "残留文件仍在：${(j:, :)leftover}"
else
  ok "无残留文件（${#stale} 项）"
fi

syntax=()
for f in "$ZDOTDIR"/.zshenv "$ZDOTDIR"/.zshrc "$ZDOTDIR"/functions.zsh "$ZDOTDIR"/lib/*.zsh; do
  zsh -n "$f" 2>/dev/null || syntax+=("${f:t}")
done
if (( $#syntax )); then
  bad "语法错误：${(j:, :)syntax}"
else
  ok "全部 zsh 文件语法正确"
fi

# ── 家目录入口 ──
if [[ -L "$HOME/.zshenv" && "$HOME/.zshenv" -ef "$ZDOTDIR/.zshenv" ]]; then
  ok "家目录入口仅 .zshenv，且已软链到仓库"
else
  bad "家目录 .zshenv 未软链到仓库（ZDOTDIR 交接依赖它）"
fi
extra=()
for f in .zshrc .zprofile .zlogin .zlogout; do
  [[ -e "$HOME/$f" || -L "$HOME/$f" ]] && extra+=("$f")
done
[[ -e "$HOME/.config/starship.toml" || -L "$HOME/.config/starship.toml" ]] &&
  extra+=(".config/starship.toml")
if (( $#extra )); then
  bad "家目录存在多余入口：${(j:, :)extra}"
else
  ok "家目录无多余入口"
fi

# ── 三种 shell 环境一致 ──
probe='
fields=(
  P
  "${EDITOR:-UNSET}"
  "$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)"
  "$([[ -n ${fpath[(r)/opt/homebrew/share/zsh/site-functions]} ]] && print Y || print N)"
)
print -r -- "${(j:|:)fields}"
'
for mode in "非交互: " "非登录交互:-i" "登录交互:-l -i"; do
  name=${mode%%:*}
  out=$(clean_zsh "${mode#*:}" "$probe")
  if [[ "$out" == "P|nvim|Y|Y" ]]; then
    ok "$name shell：EDITOR/PATH/fpath 均正确"
  else
    bad "$name shell 环境异常 → ${out:-无输出}"
  fi
done

# ── 交互 shell 状态 ──
stateprobe='
fields=(
  S
  "${#chpwd_functions[(I)*mise*]}"
  "${#chpwd_functions[(I)*direnv*]}"
  "${#chpwd_functions[(I)*zoxide*]}"
  "${STARSHIP_SHELL:-NONE}"
  "${+functions[prompt_starship_precmd]}"
  "${#precmd_functions[(I)_zsh_set_title]}"
  "$(bindkey "^[1" 2>/dev/null)"
  "$(bindkey "^A" 2>/dev/null)"
)
print -r -- "${(j:|:)fields}"
'
IFS='|' read -r _ s_mise s_direnv s_zoxide s_shell s_prompt s_title s_alt s_ctrla <<<"$(clean_zsh -i "$stateprobe")"
state_bad=0
[[ "$s_mise" == 1 ]] || { bad "mise chpwd hook 数量异常（$s_mise）"; state_bad=1; }
[[ "$s_direnv" -ge 1 ]] || { bad "direnv chpwd hook 未注册"; state_bad=1; }
[[ "$s_zoxide" == 1 ]] || { bad "zoxide 初始化次数异常（$s_zoxide，应为 1）"; state_bad=1; }
if [[ "$s_shell" != zsh || "$s_prompt" != 1 ]]; then
  bad "starship 未接管提示符（shell=$s_shell prompt=$s_prompt）"
  state_bad=1
fi
[[ "$s_title" == 1 ]] || { bad "标签标题 precmd 钩子未注册"; state_bad=1; }
[[ "$s_alt" == *dirs_jump_1* ]] || { bad "Alt+1 未绑定 dirs_jump_1 → ${s_alt:-空}"; state_bad=1; }
# EDITOR 含 "vi" 时 zsh 默认把 ^A 交给 self-insert；core.zsh 的 bindkey -e 必须守住
[[ "$s_ctrla" == *beginning-of-line* ]] ||
  { bad "Ctrl+A 未绑定 beginning-of-line → ${s_ctrla:-空}（检查 core.zsh 的 bindkey -e）"; state_bad=1; }
(( state_bad )) || ok "交互 shell：标题 / Alt+1 / Ctrl+A 与工具 hooks 检查完成"

# NO_GLOBAL_RCS 会跳过 /etc/zshrc 的 disable log；core.zsh 必须补回，否则 log show 会调内建
if [[ "$(clean_zsh -i 'whence -w log')" == "log: command" ]]; then
  ok "交互 shell 的 log 未被 zsh 内建遮蔽"
else
  bad "log 仍是 zsh 内建（检查 lib/core.zsh 的 disable log）"
fi

cachedir="$tcache/zsh/init"
if [[ -r "$cachedir/starship.zsh" && -r "$cachedir/zoxide.zsh" && -r "$cachedir/tv.zsh" ]]; then
  ok "工具 init 缓存已生成（starship/zoxide/tv）"
else
  bad "工具 init 缓存未生成"
fi

if STARSHIP_CONFIG="$ZDOTDIR/starship.toml" starship prompt >/dev/null 2>&1; then
  ok "starship.toml 可被解析"
else
  bad "starship.toml 解析失败（starship prompt 返回非零）"
fi

# ── 函数与行为回归 ──
source "$ZDOTDIR/functions.zsh"
fn_missing=()
for fn in take y ginit gnew gprune-local gacp gfix vf bak extract compress psk pk meminfo diskinfo up; do
  (( $+functions[$fn] )) || fn_missing+=("$fn")
done
if (( $#fn_missing )); then
  bad "缺少函数：${(j:, :)fn_missing}"
else
  ok "functions.zsh 关键函数齐全"
fi

if grep -qE '^[[:space:]]*alias ' "$ZDOTDIR/functions.zsh"; then
  bad "functions.zsh 中出现 alias（应全部归 lib/abbr.zsh）"
else
  ok "functions.zsh 无 alias 定义"
fi

if [[ "$(meminfo)" == 空闲:*GB ]]; then
  ok "meminfo 输出正常"
else
  bad "meminfo 输出异常 → $(meminfo)"
fi

print -r -- x > "$ftmp/a"
if b=$(bak "$ftmp/a") && [[ -f "$b" && -f "$ftmp/a" ]]; then
  ok "bak 创建时间戳备份"
else
  bad "bak 备份失败"
fi
if bak "$ftmp/missing" >/dev/null 2>&1; then
  bad "bak 对不存在的文件应返回非零"
else
  ok "bak 对不存在的文件返回非零"
fi

if (mkdir -p "$ftmp/take" && cd "$ftmp/take" && take d1 d2 d3 >/dev/null 2>&1 &&
  [[ $PWD == "$ftmp/take/d3" && -d "$ftmp/take/d1" && -d "$ftmp/take/d2" && -d "$ftmp/take/d3" ]]); then
  ok "take 创建并进入最后一级目录"
else
  bad "take 创建目录失败"
fi

mkdir -p "$ftmp/src" "$ftmp/out"
print -r -- hi > "$ftmp/src/f"
if (cd "$ftmp" && compress out.tar.gz src >/dev/null 2>&1) &&
  (cd "$ftmp/out" && extract ../out.tar.gz >/dev/null 2>&1) &&
  [[ -f "$ftmp/out/src/f" ]]; then
  ok "compress / extract 可往返压缩解压"
else
  bad "compress / extract 往返测试失败"
fi

mkdir -p "$ftmp/repo/sub"
if (cd "$ftmp/repo" &&
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t \
    GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t &&
  ginit >/dev/null 2>&1) &&
  (cd "$ftmp/repo/sub" && ! ginit >/dev/null 2>&1) &&
  (cd "$ftmp/repo" && ! ginit >/dev/null 2>&1); then
  ok "ginit 初始化仓库，并拒绝子目录与已有提交的仓库"
else
  bad "ginit 行为异常"
fi

# ── abbr（PTY + 展开）──
# 键名经过 ${(qqq)} 编码，查找必须写成 ABBR[...${(qqq)n}]。
abbr_required=(cc gs ghr rgf yaml wg grmx grbi gup ls cat vfn ghpr jqj gr dco fdh xpatch dcl dcup)
abbr_probe="
miss=()
for n in ${abbr_required}; do
  [[ -n \${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[\${(qqq)n}]} ]] || miss+=(\$n)
done
print -r -- \"A|\${#ABBR_REGULAR_SESSION_ABBREVIATIONS}|\${miss:-NONE}\"
"
abbr_out=$( { sleep 2; print -r -- "$abbr_probe"; sleep 0.6; print -r -- 'exit'; } |
  script -q /dev/null env -i HOME="$HOME" XDG_CACHE_HOME="$tcache" \
    PATH="$PATH" TERM=xterm-256color /bin/zsh -i 2>&1 |
  tr -d '\r' | grep -oE 'A\|[0-9]+\|[A-Za-z ]*' | tail -1)
if [[ "$abbr_out" == A\|*\|NONE ]]; then
  ok "abbr 已注册，同名于系统命令及关键缩写均生效（$abbr_out）"
elif [[ "$abbr_out" == A\|* ]]; then
  bad "以下缩写未注册：$abbr_out"
else
  bad "abbr 未注册（插件未加载或初始化失败）→ ${abbr_out:-无输出}"
fi

# 验证直接写入 session 字典的键值编码仍能被 zsh-abbr 正确展开
expand_out=$(clean_zsh -i 'abbr expand gs; abbr expand reload')
if [[ "$expand_out" == $'git status --short --branch\nexec zsh' ]]; then
  ok "abbr 展开结果正确（session 字典兼容）"
else
  bad "abbr 展开异常 → ${expand_out:-无输出}"
fi

# 同名与重复定义检查：仅放行刻意覆盖的同名缩写与编辑器同义缩写。
abbr_guard='
allow_cmd=(cc ls cat vi vim)
allow_dup=(v vi vim)
bad=()
dup=()
typeset -A seen
for k in ${(ok)ABBR_REGULAR_SESSION_ABBREVIATIONS}; do
  kk=${(Q)k}
  vv=${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)kk}]}
  if [[ " ${allow_cmd[*]} " != *" $kk "* ]] && whence -ma -- "$kk" >/dev/null 2>&1; then
    bad+=("$kk")
  fi
  [[ -z "$vv" ]] && continue
  if [[ -n ${seen[$vv]:-} ]]; then
    if [[ " ${allow_dup[*]} " != *" ${seen[$vv]} "* ||
          " ${allow_dup[*]} " != *" $kk "* ]]; then
      dup+=("$kk=${seen[$vv]}")
    fi
  else
    seen[$vv]=$kk
  fi
done
print -r -- "C|${bad:-NONE}"
print -r -- "D|${dup:-NONE}"
'
guard_out=$(env -i HOME="$HOME" ZDOTDIR="$ZDOTDIR" XDG_CACHE_HOME="$tcache" \
  PATH="$PATH" TERM=xterm-256color /bin/zsh -i -c "$abbr_guard" 2>/dev/null)
guard_lines=( ${(f)guard_out} )
if [[ "${guard_lines[1]}" == "C|NONE" ]]; then
  ok "缩写未与未约定命令同名"
else
  bad "缩写与命令同名 → ${guard_lines[1]#C|}"
fi
if [[ "${guard_lines[2]}" == "D|NONE" ]]; then
  ok "缩写无重复展开结果"
else
  bad "缩写重复展开 → ${guard_lines[2]#D|}"
fi

# ── 工具链 ──
tools_missing=()
for cmd in nvim git brew mise zoxide starship fzf bat eza carapace rg fd delta dust \
  yazi zellij lazygit btop procs xh jaq yq uv direnv shfmt tv gh wget moor ov \
  difft gradle mvn java tldr; do
  (( $+commands[$cmd] )) || tools_missing+=("$cmd")
done
if (( $#tools_missing )); then
  bad "工具缺失：${(j:, :)tools_missing}"
else
  ok "工具链齐全"
fi

# ── 补全引擎与历史选项 ──
# carapace 已初始化：uv/kubectl 等无 homebrew 静态补全的命令要有 compdef。
carapace_comp=$(clean_zsh -i 'print -r -- "${_comps[uv]:-NONE}|${_comps[kubectl]:-NONE}"')
if [[ "$carapace_comp" == "_carapace_completer|_carapace_completer" ]]; then
  ok "carapace 已初始化：uv/kubectl 补全已接管"
else
  bad "carapace 补全缺失 → $carapace_comp（检查 completion.zsh 的 carapace 初始化）"
fi

# 历史去重：SAVE_NO_DUPS + SHARE_HISTORY，不启用 IGNORE_ALL_DUPS。
histopts=$(clean_zsh -i 'setopt | command grep -oE "histsavenodups|histignorealldups|sharehistory" | sort')
if [[ "$histopts" == $'histsavenodups\nsharehistory' ]]; then
  ok "历史去重选项正确（SAVE_NO_DUPS + SHARE_HISTORY，无 IGNORE_ALL_DUPS）"
else
  bad "历史选项异常 → ${${(f)histopts}:-无}（应为 sharehistory+histsavenodups，且无 histignorealldups）"
fi

# ── 汇总 ──
print -r -- ""
print -r -- "通过 $pass · 失败 $fail"
if (( fail > 0 )); then
  print -u2 -r -- "[FAIL] Smoke 测试未通过"
  exit 1
fi
print -r -- "[OK] 所有 Smoke 测试通过！"
