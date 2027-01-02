#!/usr/bin/env zsh
# 配置冒烟测试：ZDOTDIR=$PWD zsh test/smoke.zsh（或 mise run test）
# 隔离原则：所有状态（HISTFILE）与缓存均指向独立临时目录，不写真实历史或真实缓存。
# 性能原则：只读交互断言合并进单个 `zsh -i` 探针（KEY=VALUE 输出），避免十余次子 shell 启动开销。

set -eu
set -o pipefail

# 隔离宿主注入的 XDG_*/PATH/MISE_*：某些终端（如桌面 AI 客户端）会给子进程注入指向其自身目录的变量，
# .zshenv 按设计继承已有值，会让 zinit/secrets 找错位置。本测试只认标准 XDG 路径，故先强制重设。
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"
unset MISE_DATA_DIR MISE_CONFIG_DIR MISE_CACHE_DIR MISE_STATE_DIR
ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/.zshenv"

pass=0 fail=0
# 不用 (( pass++ ))：pass 为 0 时返回非零，set -e 会直接终止。
ok()  { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad() { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }
check_eq() { # label actual expected
  if [[ "$2" == "$3" ]]; then
    ok "$1"
  else
    bad "$1 → 期望 [$3]，实际 [${2:-空}]"
  fi
}
rc_of() { # 运行命令并打印退出码（输出丢弃），自身恒返回 0 以兼容 set -e
  local rc=0
  "$@" >/dev/null 2>&1 || rc=$?
  print -r -- "$rc"
}

# 真实历史文件指纹：测试结束后对比，确保测试零污染。
# 并发容忍：外层终端 shell 可能在测试期间追加自己的命令，故除整文件哈希外，
# 还记录文件大小与前 N 字节哈希；收尾断言用「大小不小于初始且前缀哈希不变」代替整文件相等。
real_hist="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
real_hist_before=''
real_hist_before_size=0
real_hist_before_prefix=''
if [[ -f "$real_hist" ]]; then
  real_hist_before=$(command shasum -a 256 -- "$real_hist" 2>/dev/null || true)
  real_hist_before_size=$(command wc -c < "$real_hist" 2>/dev/null | command tr -d ' ')
  (( real_hist_before_size > 0 )) && real_hist_before_prefix=$(command head -c "$real_hist_before_size" "$real_hist" 2>/dev/null | command shasum -a 256 | command cut -d' ' -f1)
fi

# 测试临时目录：ftmp 放文件与 XDG_STATE_HOME，tcache 放 XDG_CACHE_HOME。
tmp_base="${TMPDIR:-/tmp}"
ftmp=$(command mktemp -d "${tmp_base%/}/zsh-smoke.XXXXXX")
tcache=$(command mktemp -d "${tmp_base%/}/zsh-smoke-cache.XXXXXX")
tstate="$ftmp/state"
command mkdir -p "$tstate"
smoke_pids=()
smoke_cleanup() {
  local p
  for p in "${smoke_pids[@]}"; do
    command kill -9 "$p" 2>/dev/null || true
  done
  for p in "${smoke_pids[@]}"; do
    wait "$p" 2>/dev/null || true
  done
  command rm -rf -- "$ftmp" "$tcache"
}
trap 'smoke_cleanup' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# 统一的干净环境：隔离 STATE（历史）与 CACHE（zcompdump/init 缓存）；
# 保留 DATA/CONFIG 以复用已安装的 zinit 插件、mise 运行时与全局 mise 配置（只读使用，不重装）。
clean_env=(
  env -i
  HOME="$HOME"
  ZDOTDIR="$ZDOTDIR"
  XDG_CONFIG_HOME="$HOME/.config"
  XDG_DATA_HOME="$HOME/.local/share"
  XDG_STATE_HOME="$tstate"
  XDG_CACHE_HOME="$tcache"
  PATH="$PATH"
  TERM=xterm-256color
)

clean_zsh() {
  local flags=$1 code=$2
  "${clean_env[@]}" /bin/zsh ${=flags} -c "$code" 2>/dev/null
}

print -r -- '[Smoke] 测试开始…'

# ── 基础环境 ──
env_bad=0
[[ "$ZDOTDIR" == */zsh ]] || { bad "ZDOTDIR 未指向配置仓库：$ZDOTDIR"; env_bad=1; }
[[ -n $XDG_CONFIG_HOME && -n $XDG_DATA_HOME && -n $XDG_STATE_HOME && -n $XDG_CACHE_HOME ]] ||
  { bad "XDG 目录未设置完整"; env_bad=1; }
(( env_bad )) || ok 'ZDOTDIR 与 XDG 目录已设置'

# 验证 .zshenv 在空 PATH 下也能零外部命令完成兜底（cron/launchd/env -i 场景）
empty_env=$(env -i HOME="$HOME" XDG_CACHE_HOME="$tcache" XDG_STATE_HOME="$tstate" PATH="" /bin/zsh -c \
  'print -r -- "${EDITOR:-UNSET}|$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)"' 2>&1)
check_eq '.zshenv 在空 PATH 下仍能完成环境兜底' "$empty_env" 'nvim|Y'

# 最小 PATH 下保留已有顺序，缺失兜底目录追加到末尾（不得反超已有的 /opt/homebrew/bin）
min_order=$(env -i HOME="$HOME" XDG_CACHE_HOME="$tcache" XDG_STATE_HOME="$tstate" \
  PATH="/opt/homebrew/bin:/usr/bin:/bin" /bin/zsh -c \
  'print -r -- "${path[(Ie)/opt/homebrew/bin]} ${path[(Ie)/usr/local/bin]}"' 2>&1)
min_brew=${min_order%% *}
min_local=${min_order##* }
if [[ "$min_brew" == <-> && "$min_local" == <-> ]] && (( min_brew > 0 && min_local > min_brew )); then
  ok '最小 PATH 保序：已有 /opt/homebrew/bin 仍先于补齐的 /usr/local/bin'
else
  bad "最小 PATH 排序异常 → brew=$min_brew local=$min_local"
fi

# 交互启动 stderr 必须为空
startup_stderr=$("${clean_env[@]}" /bin/zsh -i -c exit 2>&1)
check_eq '交互启动无 stderr 输出' "$startup_stderr" ''

# 外部 ZDOTDIR 被终端集成改写时，仓库路径 ZSH_CONF_DIR 与 STARSHIP_CONFIG 仍正确解析
foreign_zd=$(cd /tmp && ZDOTDIR=/tmp/nonexistent-zdotdir XDG_CONFIG_HOME="$HOME/.config" /bin/zsh -c \
  'source ~/.zshenv; print -r -- "$ZSH_CONF_DIR|$ZDOTDIR|$([[ -f $STARSHIP_CONFIG ]] && echo Y || echo N)"' 2>&1)
check_eq '外部 ZDOTDIR 干扰下 ZSH_CONF_DIR 与 STARSHIP_CONFIG 仍解析到真实仓库' \
  "$foreign_zd" "$ZDOTDIR|$ZDOTDIR|Y"

# ── 仓库文件与语法 ──
files=(.zshenv .zshrc starship.toml functions.zsh gitignore.template mise/config.toml)
# lib 模块用 glob 自动发现，新增模块无需手工改这份清单
for lib_file in "$ZDOTDIR"/lib/*.zsh(N); do files+=("lib/${lib_file:t}"); done
missing=()
for f in $files; do [[ -r "$ZDOTDIR/$f" ]] || missing+=("$f"); done
if (( $#missing )); then bad "缺少文件：${(j:, :)missing}"; else ok "关键文件齐全（${#files} 个）"; fi

stale=(.zprofile aliases.zsh .p10k.zsh lib/tools lib/prompt.zsh lib/keybindings.zsh lib/hooks.zsh)
leftover=()
for f in $stale; do [[ -e "$ZDOTDIR/$f" ]] && leftover+=("$f"); done
if (( $#leftover )); then bad "残留文件仍在：${(j:, :)leftover}"; else ok "无残留文件（${#stale} 项）"; fi

syntax=()
for f in "$ZDOTDIR"/.zshenv "$ZDOTDIR"/.zshrc "$ZDOTDIR"/functions.zsh "$ZDOTDIR"/lib/*.zsh "$ZDOTDIR"/install.sh; do
  zsh -n "$f" 2>/dev/null || syntax+=("${f:t}")
done
if (( $#syntax )); then bad "语法错误：${(j:, :)syntax}"; else ok '全部 zsh 文件语法正确'; fi

# ── 家目录入口与全局 mise 纳管 ──
if [[ -L "$HOME/.zshenv" && "$HOME/.zshenv" -ef "$ZDOTDIR/.zshenv" ]]; then
  ok '家目录入口仅 .zshenv，且已软链到仓库'
else
  bad '家目录 .zshenv 未软链到仓库（ZDOTDIR 交接依赖它）'
fi
extra=()
for f in .zshrc .zprofile .zlogin .zlogout; do
  [[ -e "$HOME/$f" || -L "$HOME/$f" ]] && extra+=("$f")
done
[[ -e "$HOME/.config/starship.toml" || -L "$HOME/.config/starship.toml" ]] &&
  extra+=('.config/starship.toml')
if (( $#extra )); then bad "家目录存在多余入口：${(j:, :)extra}"; else ok '家目录无多余入口'; fi

if [[ -L "$HOME/.config/mise/config.toml" && "$HOME/.config/mise/config.toml" -ef "$ZDOTDIR/mise/config.toml" ]]; then
  ok '全局 mise/config.toml 已软链纳入仓库'
else
  bad '全局 mise/config.toml 未软链到仓库'
fi

# ── 三种 shell 环境一致 + 非交互密钥隔离 ──
# 密钥文件是本机可选配置：存在才期望交互 shell 加载，避免全新机器 / CI 误报。
has_secrets=0
[[ -r "$HOME/.config/zsh-secrets/secrets.zsh" ]] && has_secrets=1
# 不硬编码具体密钥变量名：用 .zshrc 加载 secrets.zsh 时设置的哨兵变量 _ZSH_SECRETS_LOADED 判断「已加载」，
# 与装了哪些 key 解耦，换供应商/换机器都不误报。
secret_expect=NONE
(( has_secrets )) && secret_expect=KEY
mode_probe='print -r -- "${EDITOR:-UNSET}|$([[ :$PATH: == *:/opt/homebrew/bin:* ]] && print Y || print N)|$([[ -n ${fpath[(r)/opt/homebrew/share/zsh/site-functions]} ]] && print Y || print N)|$([[ -n ${_ZSH_SECRETS_LOADED:-} ]] && print KEY || print NONE)"'
for mode in "非交互: " "非登录交互:-i" "登录交互:-l -i"; do
  name=${mode%%:*}
  out=$(clean_zsh "${mode#*:}" "$mode_probe")
  if [[ "$name" == 非交互 ]]; then
    check_eq '非交互 shell：EDITOR/PATH/fpath 正确且不携带密钥' "$out" 'nvim|Y|Y|NONE'
  else
    check_eq "$name shell：EDITOR/PATH/fpath 正确且密钥分层符合预期（${secret_expect}）" "$out" "nvim|Y|Y|$secret_expect"
  fi
done

# 合并只读交互探针（单次启动采集所有状态，KEY=VALUE 解析进 R）──
# 先把隔离 state 中的 abbr-empty-user 改成可写，验证启动时会强制恢复 444（而非只在文件缺失时设置）。
chmod 644 "$tstate/zsh/abbr-empty-user" 2>/dev/null || true
typeset -A R=()
big_probe='
m=(${(M)chpwd_functions:#_mise_hook_chpwd}); print -r -- "mise_h=${#m}"
z=(${(M)chpwd_functions:#__zoxide_hook}); print -r -- "zoxide_h=${#z}"
t=(${(M)precmd_functions:#_zsh_set_title}); print -r -- "title_h=${#t}"
print -r -- "star_shell=${STARSHIP_SHELL:-NONE}"
print -r -- "star_prompt=${+functions[prompt_starship_precmd]}"
print -r -- "conf_fn=${+functions[conf]}"
if (( $+functions[_zsh_widget_edit_file] && $+functions[_zsh_widget_lazygit] && ! $+functions[edit_file_widget] )); then print -r -- "w_pref=1"; else print -r -- "w_pref=0"; fi
print -r -- "alt1=$(bindkey "^[1" 2>/dev/null)"
print -r -- "ctrla=$(bindkey "^A" 2>/dev/null)"
print -r -- "java_home=${JAVA_HOME:-NONE}"
print -r -- "histfile=${HISTFILE}"
[[ "$functions[dirs_jump_3]" == *"cd -3"* ]] && print -r -- "jump=1" || print -r -- "jump=0"
print -r -- "log_cmd=$(whence -w log)"
p=$(print -P -r -- "$PROMPT")
if [[ -o promptsubst && -n "$p" && "$p" != *"starship prompt"* ]]; then print -r -- "prompt_ok=1"; else print -r -- "prompt_ok=0"; fi
bad_p=()
for d in "${path[@]}"; do [[ "$d" == */polaris/* ]] && bad_p+=("$d"); done
u_path=(${(u)path})
if (( ${#bad_p} )); then print -r -- "path_bad=POLARIS"
elif (( ${#path} != ${#u_path} )); then print -r -- "path_bad=DUP"
else print -r -- "path_bad="; fi
print -r -- "secret=${_ZSH_SECRETS_LOADED:+SET}"

abbr_required=(cc gs ghr rgf yaml wg grmx grbi gup ls cat vfn vm ghpr jqj gr dco fdh xpatch dcl dcup)
amiss=()
for n in $abbr_required; do [[ -n ${_ZSH_ABBR_MAP[$n]:-} ]] || amiss+=("$n"); done
print -r -- "abbr_miss=${amiss:-NONE}"
if (( ${#_ZSH_ABBR_MAP} == ${#ABBR_REGULAR_SESSION_ABBREVIATIONS} && ${#_ZSH_ABBR_MAP} > 0 )); then
  print -r -- "abbr_sync=1"
else
  print -r -- "abbr_sync=0"
fi
allow_cmd=(cc ls cat vi vim)
allow_dup=(v vi vim)
acmd=() adup=()
typeset -A seen
for k in ${(ok)_ZSH_ABBR_MAP}; do
  vv="${_ZSH_ABBR_MAP[$k]}"
  if [[ " ${allow_cmd[*]} " != *" $k "* ]] && whence -ma -- "$k" >/dev/null 2>&1; then acmd+=("$k"); fi
  [[ -z "$vv" ]] && continue
  if [[ -n ${seen[$vv]:-} ]]; then
    if [[ " ${allow_dup[*]} " != *" ${seen[$vv]} "* || " ${allow_dup[*]} " != *" $k "* ]]; then adup+=("$k"); fi
  else
    seen[$vv]=$k
  fi
done
print -r -- "abbr_bad_cmd=${acmd:-NONE}"
print -r -- "abbr_bad_dup=${adup:-NONE}"
[[ $(abbr expand gs) == "git status --short --branch" && $(abbr expand reload) == "exec zsh" ]] && print -r -- "abbr_exp=1" || print -r -- "abbr_exp=0"
print -r -- "abbr_uf=${ABBR_USER_ABBREVIATIONS_FILE:-UNSET}"
print -r -- "carapace=${_comps[uv]:-NONE}|${_comps[kubectl]:-NONE}"
[[ -o histsavenodups && -o sharehistory && ! -o histignorealldups ]] && print -r -- "hist_ok=1" || print -r -- "hist_ok=0"

# YSU-abbr：模拟真实 widget 作用域（emulate -LR zsh + local -A reply）调用 abbr-expand-line，
# 验证 wrapper 在 association-local 场景下也能捕获展开键，随后验证防自指、手敲提醒与 1 字符降噪。
msg=()
ysu_message() { msg+=("$2→$3") }
_ysu_test_expand() {
  emulate -LR zsh
  local -A reply
  LBUFFER="gs" RBUFFER=""
  abbr-expand-line "$LBUFFER" "$RBUFFER" >/dev/null 2>&1
  typeset -g _ysu_test_key=${reply[abbreviation]:-NONE}
}
_ysu_test_expand
print -r -- "ysu_exp_key=${_ysu_test_key:-NONE}"
print -r -- "ysu_keys_before=${#_ysu_abbr_keys}"
_ysu_abbr_preexec "git status --short --branch -s"
print -r -- "ysu_self_cnt=${#msg}"
print -r -- "ysu_keys_after=${#_ysu_abbr_keys}"
msg=()
_ysu_abbr_preexec "git status --short --branch"
print -r -- "ysu_man_cnt=${#msg}"
print -r -- "ysu_man_first=${msg[1]:-NONE}"
msg=()
_ysu_abbr_preexec "git --version"
print -r -- "ysu_short_cnt=${#msg}"
msg=()
YSU_IGNORED_ALIASES=(gs gss)
_ysu_abbr_preexec "git status --short --branch"
print -r -- "ysu_ignored_cnt=${#msg}"
unset YSU_IGNORED_ALIASES
'
while IFS='=' read -r k v; do [[ -n "$k" ]] && R[$k]="$v"; done <<< "$(clean_zsh -i "$big_probe")"

state_bad=0
[[ "${R[mise_h]:-0}" == 1 ]] || { bad "mise chpwd hook 数量异常（${R[mise_h]:-无}）"; state_bad=1; }
[[ "${R[zoxide_h]:-0}" == 1 ]] || { bad "zoxide 初始化次数异常（${R[zoxide_h]:-无}）"; state_bad=1; }
if [[ "${R[star_shell]:-}" != zsh || "${R[star_prompt]:-}" != 1 ]]; then
  bad "starship 未接管提示符（shell=${R[star_shell]:-} prompt=${R[star_prompt]:-}）"; state_bad=1
fi
[[ "${R[title_h]:-}" == 1 ]] || { bad "标签标题 precmd 钩子未注册（${R[title_h]:-}）"; state_bad=1; }
[[ "${R[alt1]:-}" == *dirs_jump_1* ]] || { bad "Alt+1 未绑定 dirs_jump_1 → ${R[alt1]:-空}"; state_bad=1; }
[[ "${R[ctrla]:-}" == *beginning-of-line* ]] || { bad "Ctrl+A 未绑定 beginning-of-line → ${R[ctrla]:-空}"; state_bad=1; }
[[ "${R[java_home]:-}" == "$HOME/.local/share/mise/installs/java/"* ]] || { bad "zsh -i -c 下 JAVA_HOME 未就绪 → ${R[java_home]:-}"; state_bad=1; }
[[ "${R[histfile]:-}" == "$tstate/zsh/history" ]] || { bad "测试 HISTFILE 未隔离到沙箱 → ${R[histfile]:-}"; state_bad=1; }
(( state_bad )) || ok '交互 shell（含 -i -c）：mise/zoxide hooks 精确计数、JAVA_HOME、提示符钩子与键位全部正确'

check_eq '常用配置文件入口 conf 已定义' "${R[conf_fn]:-0}" '1'
check_eq 'widget 函数统一使用 _zsh_widget_ 前缀且不残留旧名' "${R[w_pref]:-0}" '1'
check_eq 'Alt+N 目录栈跳转与 dirs -v 编号一致（cd -N，兼容 PUSHD_MINUS）' "${R[jump]:-0}" '1'
if [[ -r "$HOME/.config/zsh-secrets/secrets.zsh" ]]; then
  check_eq '交互 shell 已从外部 secrets.zsh 加载密钥' "${R[secret]:-}" 'SET'
fi
check_eq '交互 shell 的 log 未被 zsh 内建遮蔽' "${R[log_cmd]:-}" 'log: command'
check_eq 'starship 提示符可正常渲染（PROMPT_SUBST 开启且 $(...) 已展开）' "${R[prompt_ok]:-0}" '1'
check_eq 'PATH 不含 zinit polaris 且无重复目录' "${R[path_bad]-FAIL}" ''

if STARSHIP_CONFIG="$ZDOTDIR/starship.toml" starship prompt >/dev/null 2>&1; then
  ok 'starship.toml 可被解析'
else
  bad 'starship.toml 解析失败（starship prompt 返回非零）'
fi

# ── abbr（公开视图 _ZSH_ABBR_MAP + session 字典同步 + 持久化禁用）──
check_eq 'abbr 关键缩写均已注册到 _ZSH_ABBR_MAP' "${R[abbr_miss]:-MISSING}" 'NONE'
check_eq '_ZSH_ABBR_MAP 与 zsh-abbr session 字典数量一致' "${R[abbr_sync]:-0}" '1'
check_eq '缩写未与未约定命令同名' "${R[abbr_bad_cmd]:-FAIL}" 'NONE'
check_eq '缩写无重复展开结果' "${R[abbr_bad_dup]:-FAIL}" 'NONE'
check_eq 'abbr 展开结果正确（session 字典兼容）' "${R[abbr_exp]:-0}" '1'

user_file="${R[abbr_uf]:-UNSET}"
real_uf="$HOME/.local/state/zsh/abbr-empty-user"
if [[ "$user_file" == "$tstate/zsh/abbr-empty-user" && -f "$user_file" && ! -s "$user_file" && \
      -f "$real_uf" && ! -s "$real_uf" && ! -w "$real_uf" ]]; then
  ok 'zsh-abbr 用户持久化指向只读空普通文件（唯一来源为 abbr.zsh，无 -f 误判开销）'
else
  bad "zsh-abbr 持久化文件未正确禁用 → user_file=$user_file"
fi
if [[ -f "$tstate/zsh/abbr-empty-user" && ! -w "$tstate/zsh/abbr-empty-user" ]]; then
  ok '隔离 state 中重建的 abbr-empty-user 自动为只读（444）'
else
  bad "重建的 abbr-empty-user 可写或缺失 → $(ls -l "$tstate/zsh/abbr-empty-user" 2>&1)"
fi

# ── YSU-abbr（展开来源捕获 + O(1) 防自指 + 1 字符降噪）──
check_eq 'abbr-expand-line wrapper 正确记录展开键' "${R[ysu_exp_key]:-}" 'gs'
check_eq 'abbr-expand-line wrapper 将键加入追踪数组' "${R[ysu_keys_before]:-}" '1'
check_eq '经 abbr 展开的命令（含追加参数）不触发自指提醒' "${R[ysu_self_cnt]:-FAIL}" '0'
check_eq 'preexec 后追踪数组已清空' "${R[ysu_keys_after]:-FAIL}" '0'
check_eq '手敲完整命令只产生 1 条提醒且取最优缩写' "${R[ysu_man_cnt]:-}" '1'
check_eq '手敲完整命令提醒内容正确（gs）' "${R[ysu_man_first]:-}" 'git status --short --branch→gs'
check_eq '1 字符缩写（g→git）降噪不提醒' "${R[ysu_short_cnt]:-FAIL}" '0'
check_eq 'YSU_IGNORED_ALIASES 命中的缩写不提醒' "${R[ysu_ignored_cnt]:-FAIL}" '0'

# ── 缓存（init 缓存、过滤钩子、mise PATH 快照剔除）──
cachedir="$tcache/zsh/init"
if [[ -r "$cachedir/starship.zsh" && -r "$cachedir/zoxide.zsh" && -r "$cachedir/tv.zsh" && -r "$cachedir/mise_activate.zsh" ]]; then
  ok '工具 init 缓存已生成到测试缓存目录（starship/zoxide/tv/mise）'
else
  bad '工具 init 缓存未完整生成'
fi
if [[ -r "$cachedir/mise_activate.zsh" ]] && ! command grep -qE '^export (PATH|__MISE_ORIG_PATH)=' "$cachedir/mise_activate.zsh"; then
  ok 'mise_activate 缓存已通过过滤钩子剔除 PATH 快照行'
else
  bad 'mise_activate 缓存仍含 export PATH= 快照行或未生成'
fi

# 过滤缓存单元测试（隔离 XDG_CACHE_HOME 与假命令）：过滤生效、非零退出码不被管道掩盖且不落盘坏缓存。
command mkdir -p "$ftmp/fakebin"
print -r -- '#!/bin/sh
echo GOOD=1
echo BAD_LINE=1' > "$ftmp/fakebin/myinit"
print -r -- '#!/bin/sh
echo SHOULD_NOT_CACHE
exit 7' > "$ftmp/fakebin/mybad"
command chmod +x "$ftmp/fakebin/myinit" "$ftmp/fakebin/mybad"
filter_out=$("${clean_env[@]}" XDG_CACHE_HOME="$ftmp/filtercache" PATH="$ftmp/fakebin:$PATH" /bin/zsh -c '
  source "$1/lib/init-cache.zsh"
  _flt() { while IFS= read -r l; do [[ "$l" == BAD* ]] || print -r -- "$l"; done }
  _ZSH_INIT_CACHE_FILTER=_flt
  ok1=0; _zsh_cached_init flt myinit >/dev/null 2>&1 && ok1=1
  cache_body=$(cat "$XDG_CACHE_HOME/zsh/init/flt.zsh" 2>/dev/null)
  _zsh_init_cache_key myinit; key1=$REPLY
  _flt() { while IFS= read -r l; do [[ "$l" == BAD* ]] && continue; print -r -- "$l"; done }
  _zsh_init_cache_key myinit; key2=$REPLY
  [[ "$key1" != "$key2" ]] && key_changed=1 || key_changed=0
  rc_bad=0; _zsh_cached_init flt_bad mybad >/dev/null 2>&1 || rc_bad=$?
  [[ ! -e "$XDG_CACHE_HOME/zsh/init/flt_bad.zsh" ]] && no_bad_file=1 || no_bad_file=0
  print -r -- "$ok1|$([[ "$cache_body" != *BAD_LINE* && "$cache_body" == *GOOD=1* ]] && print 1 || print 0)|$(( rc_bad != 0 ))|$no_bad_file|$key_changed"
' _ "$ZDOTDIR" 2>/dev/null)
check_eq '_zsh_cached_init 过滤钩子、原子落盘、失败不落盘与 key 随钩子体变化' "$filter_out" '1|1|1|1|1'

# ── _zsh_path_reset 保序（当前进程子 shell 内执行，无需重开 zsh）──
command mkdir -p "$ftmp/prefer"
reset_out=$(d="$ftmp/prefer"; path=("$d" $path); _zsh_path_reset; print -r -- "${path[1]}|${path[(Ie)$d]}")
check_eq '_zsh_path_reset 保序：前置目录仍居首位（local.zsh 优先不被降级）' "$reset_out" "$ftmp/prefer|1"

# ── 函数与行为回归 ──
source "$ZDOTDIR/functions.zsh"
fn_missing=()
for fn in take y conf ginit gnew gprune-local gacp gfix gclean grh gbrD gpsf gca gcam gplr dprune vf bak extract compress psk pk meminfo diskinfo up bid jsonl; do
  (( $+functions[$fn] )) || fn_missing+=("$fn")
done
if (( $#fn_missing )); then bad "缺少函数：${(j:, :)fn_missing}"; else ok 'functions.zsh 关键函数齐全（含 bid/jsonl）'; fi

if grep -qE '^[[:space:]]*alias ' "$ZDOTDIR/functions.zsh"; then
  bad 'functions.zsh 中出现 alias（应全部归 lib/abbr.zsh）'
else
  ok 'functions.zsh 无 alias 定义'
fi

if [[ "$(meminfo)" == 空闲:*GB ]]; then
  ok 'meminfo 输出正常'
else
  bad "meminfo 输出异常 → $(meminfo)"
fi

# jsonl：支持文件参数与 stdin 两种输入，参数 >1 返回 2（防止管道类缩写把文件参数错传给 bat）
print -r -- '{"b":1,"a":[true,null]}' > "$ftmp/sample.json"
jl_file=$(jsonl "$ftmp/sample.json")
jl_stdin=$(jsonl < "$ftmp/sample.json")
jl_bad_rc=$(rc_of jsonl a b)
if [[ "$jl_file" == "$jl_stdin" && "$jl_file" == *'"b": 1'* && "$jl_bad_rc" == 2 ]]; then
  ok 'jsonl 文件参数/stdin 输出一致（文件交给 jaq/json.tool）且拒绝多余参数'
else
  bad 'jsonl 行为异常'
fi

print -r -- x > "$ftmp/a"
if b=$(bak "$ftmp/a") && [[ -f "$b" && -f "$ftmp/a" ]]; then ok 'bak 创建时间戳备份'; else bad 'bak 备份失败'; fi
check_eq 'bak 对不存在的文件返回非零' "$(rc_of bak "$ftmp/missing")" '1'

# conf：清单去重、CONF_EXTRA_FILES 追加、敏感路径禁用预览（stub fzf 避免交互）
confbin="$ftmp/confbin"
command mkdir -p "$confbin" "$ftmp/zsh-secrets" "$ftmp/extra-sensitive"
command cat > "$confbin/fzf" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" > "$CONF_TEST_ARGS"
cat > "$CONF_TEST_LIST"
if [ -n "${CONF_TEST_SELECT:-}" ]; then
  printf '%s\n' "$CONF_TEST_SELECT"
else
  tail -n 1 "$CONF_TEST_LIST"
fi
EOF
command cat > "$confbin/fake-editor" <<'EOF'
#!/bin/sh
printf '%s\n' "$1" > "$CONF_TEST_PICKED"
EOF
command chmod +x "$confbin/fzf" "$confbin/fake-editor"
print -r -- 'PLAIN_CONTENT' > "$ftmp/plain.conf"
print -r -- 'TOPSECRET' > "$ftmp/zsh-secrets/secrets.zsh"
print -r -- 'EXTRA_SECRET' > "$ftmp/extra-sensitive/a.txt"
print -r -- 'extra' > "$ftmp/extra.conf"

conf_run() { # select [conf 参数...]
  local select="$1"; shift
  (
    path=("$confbin" $path)
    EDITOR="$confbin/fake-editor"
    CONF_TEST_ARGS="$ftmp/conf.args" CONF_TEST_LIST="$ftmp/conf.list" CONF_TEST_PICKED="$ftmp/conf.picked"
    CONF_TEST_SELECT="$select"
    export PATH EDITOR CONF_TEST_ARGS CONF_TEST_LIST CONF_TEST_PICKED CONF_TEST_SELECT
    conf "$@"
  ) 2>&1
}

conf_ok=1
zd_real="${ZDOTDIR:A}"
extra_real="${ftmp:A}/extra.conf"
CONF_EXTRA_FILES=("$ftmp/extra.conf" "$zd_real/functions.zsh")
CONF_NO_PREVIEW=("*/extra-sensitive/*")
conf_run "$extra_real" zsh >/dev/null
picked=$(command cat "$ftmp/conf.picked" 2>/dev/null)
list="$ftmp/conf.list"
[[ "$picked" == "$extra_real" ]] || { bad "conf 未打开选中文件 → ${picked:-空}"; conf_ok=0; }
[[ "$(command grep -cxF -- "$extra_real" "$list")" == 1 ]] || { bad 'conf 未包含或重复包含 CONF_EXTRA_FILES'; conf_ok=0; }
[[ "$(command grep -cxF -- "$zd_real/functions.zsh" "$list")" == 1 ]] || { bad 'conf 候选清单未按真实路径去重'; conf_ok=0; }
query_seen=$(command awk 'prev { print; exit } $0 == "--query" { prev = 1 }' "$ftmp/conf.args")
preview_cmd=$(command awk 'prev { print; exit } $0 == "--preview" { prev = 1 }' "$ftmp/conf.args")
[[ "$query_seen" == zsh && -n "$preview_cmd" ]] || { bad 'conf 未把查询传给 fzf 或缺少 --preview'; conf_ok=0; }
(( conf_ok )) && ok 'conf 文件清单去重并把查询与预览脚本传给 fzf'

conf_preview() { # path → 用 zsh 运行 conf 生成的 preview 脚本（模拟 fzf 把 {} 替换为单引号路径）
  local quoted="'$1'"
  /bin/zsh -c "${preview_cmd//\{\}/$quoted}" 2>&1
}
sec_out=$(conf_preview "$ftmp/zsh-secrets/secrets.zsh")
plain_out=$(conf_preview "$ftmp/plain.conf")
custom_out=$(conf_preview "$ftmp/extra-sensitive/a.txt")
if [[ "$sec_out" == *禁用预览* && "$sec_out" != *TOPSECRET* && \
      "$plain_out" == *PLAIN_CONTENT* && \
      "$custom_out" == *禁用预览* && "$custom_out" != *EXTRA_SECRET* ]]; then
  ok 'conf 敏感路径禁用预览（含 CONF_NO_PREVIEW 追加）'
else
  bad "conf 预览保护异常 → secret=${sec_out:-空} plain=${plain_out:-空} custom=${custom_out:-空}"
fi

# 含 ) ; 空格与重定向字符的特殊模式：拼进 case 字符串的旧实现会产生语法错误或执行载荷
rm -f "$ftmp/conf_injected"
CONF_NO_PREVIEW=("*/x); print -r PWNED >> $ftmp/conf_injected; #" "$HOME/*")
evil_out=$(conf_preview "$ftmp/plain.conf")
if [[ "$evil_out" == *PLAIN_CONTENT* && ! -e "$ftmp/conf_injected" ]]; then
  ok 'conf 特殊字符预览模式按纯参数处理，不拼进 shell 代码'
else
  bad "conf 特殊字符模式处理异常 → out=${evil_out:-空} marker=$([[ -e "$ftmp/conf_injected" ]] && echo yes || echo no)"
fi

unset CONF_EXTRA_FILES CONF_NO_PREVIEW
conf_run "$zd_real/functions.zsh" >/dev/null
if [[ "$(command cat "$ftmp/conf.picked" 2>/dev/null)" == "$zd_real/functions.zsh" && \
      "$(command grep -c '^$' "$ftmp/conf.list")" == 0 ]]; then
  ok 'conf 未设置 CONF_EXTRA_FILES/CONF_NO_PREVIEW 时正常工作且清单无空条目'
else
  bad 'conf 未设置可选变量时异常'
fi

if (mkdir -p "$ftmp/take" && cd "$ftmp/take" && take d1 d2 d3 >/dev/null 2>&1 &&
  [[ $PWD == "$ftmp/take/d3" && -d "$ftmp/take/d1" && -d "$ftmp/take/d2" && -d "$ftmp/take/d3" ]]); then
  ok 'take 平级创建目录并进入最后一个'
else
  bad 'take 创建目录失败'
fi

mkdir -p "$ftmp/src" "$ftmp/out"
print -r -- hi > "$ftmp/src/f"
if (cd "$ftmp" && compress out.tar.gz src >/dev/null 2>&1) &&
  (cd "$ftmp/out" && extract ../out.tar.gz >/dev/null 2>&1) &&
  [[ -f "$ftmp/out/src/f" ]]; then
  ok 'compress / extract 可往返压缩解压'
else
  bad 'compress / extract 往返测试失败'
fi

# extract 失败路径必须返回非零；支持 tar.xz（tar xf 自动识别压缩算法）。
# 注：损坏包测试在独立子目录里运行——macOS bsdtar 对非 gzip 文本可能回退按 mtree 解析并创建条目文件。
command mkdir -p "$ftmp/junk" "$ftmp/xz_out"
print -r -- not-a-gzip > "$ftmp/bad.tar.gz"
print -r -- data > "$ftmp/file.unknownext"
ex_missing_rc=$(rc_of extract "$ftmp/missing.gz")
ex_unknown_rc=$(cd "$ftmp/junk" && rc_of extract "$ftmp/file.unknownext")
ex_corrupt_rc=$(cd "$ftmp/junk" && rc_of extract "$ftmp/bad.tar.gz")
xz_ok=0
(cd "$ftmp" && command tar cJf xz_src.tar.xz src 2>/dev/null) &&
  (cd "$ftmp/xz_out" && extract ../xz_src.tar.xz >/dev/null 2>&1) && xz_ok=1 || true
if [[ "$ex_missing_rc" != 0 && "$ex_unknown_rc" != 0 && "$ex_corrupt_rc" != 0 && "$xz_ok" == 1 && -f "$ftmp/xz_out/src/f" ]]; then
  ok 'extract 对缺失/未知格式/损坏包返回非零，且支持 tar.xz'
else
  bad "extract 返回码或 tar.xz 异常 → missing=$ex_missing_rc unknown=$ex_unknown_rc corrupt=$ex_corrupt_rc xz=$xz_ok"
fi

# extract 对以 - 开头的文件名加 ./ 前缀，不被解压工具当作选项。
command mkdir -p "$ftmp/dash"
print -r -- dashdata | command gzip > "$ftmp/dash/-dash.gz"
if (cd "$ftmp/dash" && extract -dash.gz >/dev/null 2>&1) && [[ -f "$ftmp/dash/-dash" && "$(command cat -- "$ftmp/dash/-dash")" == dashdata ]]; then
  ok 'extract 支持以 - 开头的文件名'
else
  bad 'extract 对以 - 开头的文件名处理失败'
fi

# .zshenv 在 local.zsh 不存在且在 set -e 脚本中被 source 时，必须返回 0 继续执行
command mkdir -p "$ftmp/envtest"
command cp "$ZDOTDIR/.zshenv" "$ftmp/envtest/.zshenv"
zshenv_rc=0
zshenv_out=$(env -i HOME="$HOME" PATH="" /bin/zsh -c \
  'set -e; source "$1"; print -r -- AFTER_ENV' _ "$ftmp/envtest/.zshenv" 2>&1) || zshenv_rc=$?
if (( zshenv_rc == 0 )) && [[ "$zshenv_out" == AFTER_ENV ]]; then
  ok '.zshenv 在 local.zsh 缺失时 source 仍返回 0（set -e 兼容）'
else
  bad ".zshenv 返回值污染 set -e → rc=$zshenv_rc out=$zshenv_out"
fi

# 所有 zinit 插件必须 ver pin，且 _ZSH_PLUGIN_PINS 与加载行前一行完全一致。
source "$ZDOTDIR/lib/plugins.zsh"
typeset -a pin_missing=()
for repo sha in "${(@kv)_ZSH_PLUGIN_PINS}"; do
  line_no=$(command grep -n "zinit light $repo" "$ZDOTDIR/lib/plugins.zsh" | command cut -d: -f1)
  [[ -n "$line_no" ]] || { pin_missing+=("$repo:未加载"); continue }
  prev_line=$(command sed -n "$(( line_no - 1 ))p" "$ZDOTDIR/lib/plugins.zsh")
  [[ "$prev_line" == *"ver'$sha'"* ]] || pin_missing+=("$repo:sha 不一致")
done
plugin_load_count=$(command grep -c '^zinit light ' "$ZDOTDIR/lib/plugins.zsh")
if (( ${#pin_missing} == 0 && plugin_load_count == ${#_ZSH_PLUGIN_PINS} )); then
  ok '全部 zinit 插件已 ver pin，映射表与加载项一致'
else
  bad "插件 pin 校验失败 → missing=${(j: :)pin_missing} count=$plugin_load_count map=${#_ZSH_PLUGIN_PINS}"
fi

# up 只更新 brew/mise/uv/tldr，不更新锁定的 zinit 插件；--verify 额外跑 lint + test。
upbin="$ftmp/upbin"
command mkdir -p "$upbin"
for fake_tool in brew mise uv tldr; do
  command cat > "$upbin/$fake_tool" <<'EOF'
#!/bin/sh
printf '%s %s\n' "${0##*/}" "$*" >> "$UP_TEST_LOG"
exit 0
EOF
done
command chmod +x "$upbin"/*
up_out=$( (
  path=("$upbin" /usr/bin /bin)
  export UP_TEST_LOG="$ftmp/up_calls"
  zinit() { print -r -- "zinit $*" >> "$UP_TEST_LOG"; }
  command rm -f "$UP_TEST_LOG"
  up
  print -r -- "rc=$?"
  up --verify
  print -r -- "verify_rc=$?"
) 2>&1)
up_calls=$(command cat "$ftmp/up_calls" 2>/dev/null || true)
if [[ "$up_out" == *"rc=0"* && "$up_out" == *"verify_rc=0"* &&
      "$up_calls" != *"zinit "* &&
      "$up_calls" == *"mise run lint"* && "$up_calls" == *"mise run test"* &&
      "$up_calls" == *"brew update"* && "$up_calls" == *"uv tool upgrade --all"* ]]; then
  ok 'up 不更新锁定插件，--verify 运行 lint + test'
else
  bad "up 行为异常 → out=$up_out calls=$up_calls"
fi

# gprune-local 默认以 main 为基准而非当前 HEAD
mkdir -p "$ftmp/gp"
gp_ok=1
(
  cd "$ftmp/gp" || exit 1
  git init -q -b main
  git -c user.name=t -c user.email=t@t commit -q --allow-empty -m A
  git branch merged_into_main
  git checkout -q -b feature
  git -c user.name=t -c user.email=t@t commit -q --allow-empty -m B
  git branch merged_only_into_feature
  gprune-local >/dev/null 2>&1 || exit 1
  git show-ref --verify -q refs/heads/merged_into_main && exit 1
  git show-ref --verify -q refs/heads/merged_only_into_feature || exit 1
  git show-ref --verify -q refs/heads/main || exit 1
  exit 0
) || gp_ok=0
if (( gp_ok )); then ok 'gprune-local 以 main 为基准（未合并分支不误删、当前分支保留）'; else bad 'gprune-local 基准语义异常'; fi

mkdir -p "$ftmp/repo/sub"
if (cd "$ftmp/repo" &&
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t \
    GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t &&
  ginit >/dev/null 2>&1) &&
  (cd "$ftmp/repo/sub" && ! ginit >/dev/null 2>&1) &&
  (cd "$ftmp/repo" && ! ginit >/dev/null 2>&1); then
  ok 'ginit 初始化仓库，并拒绝子目录与已有提交的仓库'
else
  bad 'ginit 行为异常'
fi

# ginit 大文件提示不得误报：201 个文件 + 自动生成的 .gitignore = 202 个暂存文件
command mkdir -p "$ftmp/bigrepo"
for _gi in {1..201}; do print -r -- x > "$ftmp/bigrepo/f$_gi"; done
big_rc=0
big_err=$(cd "$ftmp/bigrepo" && ginit 2>&1) || big_rc=$?
if (( big_rc != 0 )) && [[ "$big_err" == *"已暂存 202 个文件"* && "$big_err" != *"50MB"* ]]; then
  ok 'ginit 非交互拦截 >200 文件，且无误报大文件提示'
else
  bad "ginit 拦截/提示异常 → rc=$big_rc msg=${big_err:-无输出}"
fi

# pk 安全性回归：mock lsof 验证只杀 LISTEN 进程，不误杀客户端连接，拒绝非法端口。
mockbin="$ftmp/mockbin"
command mkdir -p "$mockbin"
command cat > "$mockbin/lsof" <<'EOF'
#!/bin/zsh
if [[ "$*" == *-sTCP:LISTEN* ]]; then
  print -r -- "$MOCK_LISTEN_PID"
else
  print -l -- "$MOCK_LISTEN_PID" "$MOCK_CLIENT_PID"
fi
EOF
command chmod +x "$mockbin/lsof"

pk_rc() { # port → 打印 pk 退出码（在子 shell 中隔离 PATH 与确认变量）
  local rc=0
  ( path=("$mockbin" $path); export PATH; ZSH_KILL_YES=1 pk "$1" ) >/dev/null 2>&1 || rc=$?
  print -r -- "$rc"
}

# 非僵尸存活检查与截止轮询（替代固定 sleep 0.3 + kill -0，避免负载高时抖动与僵尸误判）
test_pid_alive() {
  command kill -0 "$1" 2>/dev/null
}
test_wait_gone() {
  local -i i
  for i in {1..40}; do
    test_pid_alive "$1" || return 0
    command sleep 0.05
  done
  return 1
}

command sleep 30 & listen_pid=$!
smoke_pids+=("$listen_pid")
command sleep 30 & client_pid=$!
smoke_pids+=("$client_pid")
export MOCK_LISTEN_PID=$listen_pid MOCK_CLIENT_PID=$client_pid
pk_sub_rc=$(pk_rc 18080)
pk_ok=1
if ! test_wait_gone "$listen_pid"; then { bad 'pk 未能结束监听进程'; pk_ok=0; } fi
if ! test_pid_alive "$client_pid"; then { bad 'pk 误杀了非监听的外部连接客户端进程'; pk_ok=0; } fi
for bad_port in abc 0 99999; do
  pk_bad_rc=$(pk_rc "$bad_port")
  if (( pk_bad_rc != 2 )); then bad "pk 对非法端口 $bad_port 未返回 2（得到 $pk_bad_rc）"; pk_ok=0; fi
done

# 非交互未确认必须拒绝（与 ginit/gacp 同策略）：不设 ZSH_KILL_YES 时 rc=1 且不发送信号。
# stdin/stdout 均重定向，确保 _zsh_confirm 走非 TTY 拒绝分支，避免在真终端下阻塞等待输入。
pk_refuse_rc=0
( path=("$mockbin" $path); export PATH; pk 18080 ) </dev/null >/dev/null 2>&1 || pk_refuse_rc=$?
if (( pk_refuse_rc == 1 )); then
  ok 'pk 非交互未确认拒绝执行'
else
  bad "pk 非交互未确认未拒绝 → rc=$pk_refuse_rc"; pk_ok=0
fi

# 顽固进程（忽略 SIGTERM）不谎报“已结束”：PK_TIMEOUT_MS=300 快速验证非零退出与未结束提示
/bin/zsh -c 'trap "" TERM; exec /bin/sleep 30' & stubborn_pid=$!
smoke_pids+=("$stubborn_pid")
export MOCK_LISTEN_PID=$stubborn_pid
stubborn_rc=0
stubborn_msg=$(PK_TIMEOUT_MS=300 ZSH_KILL_YES=1 zsh -c '
  source "$1/functions.zsh"
  path=("$2" $path)
  pk 18080
' _ "$ZDOTDIR" "$mockbin" 2>&1) || stubborn_rc=$?
if (( stubborn_rc != 0 )) && [[ "$stubborn_msg" == *未在* && "$stubborn_msg" != *已结束端口* ]] && test_pid_alive "$stubborn_pid"; then
  ok 'pk 对忽略信号的进程如实报告未退出并返回非零'
else
  bad "pk 顽固进程结果异常 → rc=$stubborn_rc msg=$stubborn_msg"
fi

command kill -9 "$listen_pid" "$client_pid" "$stubborn_pid" 2>/dev/null || true
wait "$listen_pid" "$client_pid" "$stubborn_pid" 2>/dev/null || true
smoke_pids=()
unset MOCK_LISTEN_PID MOCK_CLIENT_PID
if (( pk_ok && pk_sub_rc == 0 )); then
  ok 'pk 只结束 TCP LISTEN 监听进程，不误伤客户端连接，且拒绝非法端口'
fi

# ps 失败且无输出时 _zsh_running_pids 必须回退 kill -0，避免空结果被 pk 误判为「已全部退出」。
psfailbin="$ftmp/psfailbin"
command mkdir -p "$psfailbin"
print -r -- '#!/bin/sh
exit 1' > "$psfailbin/ps"
command chmod +x "$psfailbin/ps"
command sleep 30 & fallback_pid=$!
smoke_pids+=("$fallback_pid")
fallback_out=$( ( path=("$psfailbin" $path); reply=(); _zsh_running_pids "$fallback_pid"; print -r -- "${reply[*]}" ) 2>/dev/null)
command kill -9 "$fallback_pid" 2>/dev/null || true
wait "$fallback_pid" 2>/dev/null || true
if [[ "$fallback_out" == "$fallback_pid" ]]; then
  ok 'ps 失败无输出时 _zsh_running_pids 回退 kill -0 判定存活'
else
  bad "_zsh_running_pids ps 失败回退异常 → out=${fallback_out:-空} pid=$fallback_pid"
fi

# ── 工具链与补全/历史选项 ──
tools_missing=()
for cmd in nvim git brew mise zoxide starship fzf bat eza carapace rg fd delta dust \
  yazi zellij lazygit btop procs xh jaq yq uv shfmt tv gh wget moor ov \
  difft gradle mvn java tldr nolive; do
  (( $+commands[$cmd] )) || tools_missing+=("$cmd")
done
if (( $#tools_missing )); then bad "工具缺失：${(j:, :)tools_missing}"; else ok '工具链齐全'; fi

check_eq 'carapace 已初始化：uv/kubectl 补全已接管' "${R[carapace]:-NONE}" '_carapace_completer|_carapace_completer'
check_eq '历史去重选项正确（SAVE_NO_DUPS + SHARE_HISTORY，无 IGNORE_ALL_DUPS）' "${R[hist_ok]:-0}" '1'
autoload -Uz compaudit
if [[ -z "$(compaudit 2>/dev/null || true)" ]]; then
  ok 'compaudit 无不安全 fpath 目录'
else
  bad "compaudit 告警：$(compaudit 2>/dev/null || true)"
fi

# ── 真实历史零污染自检 ──
# smoke 自身已隔离 HISTFILE，真实历史不应被改写；但外层终端壳可能并发追加，故断言放宽为
# 「大小不小于初始 且 原有前缀内容逐字节不变」——只增尾部视为外部追加，不算污染；
# 若前缀哈希变化或文件变小，则确系本测试误写，判定失败。
real_hist_polluted=0
if [[ -f "$real_hist" && -n "$real_hist_before" ]]; then
  real_hist_after_size=$(command wc -c < "$real_hist" 2>/dev/null | command tr -d ' ')
  if (( real_hist_after_size < real_hist_before_size )); then
    real_hist_polluted=1
  elif (( real_hist_before_size > 0 )); then
    real_hist_after_prefix=$(command head -c "$real_hist_before_size" "$real_hist" 2>/dev/null | command shasum -a 256 | command cut -d' ' -f1)
    [[ "$real_hist_after_prefix" == "$real_hist_before_prefix" ]] || real_hist_polluted=1
  fi
fi
if (( real_hist_polluted )); then
  bad "真实历史文件被改写（size_before=$real_hist_before_size size_after=${real_hist_after_size:-?}）"
else
  ok '真实历史文件未被测试改写（容忍外层终端并发追加）'
fi

# ── 汇总 ──
print -r -- ''
print -r -- "通过 $pass · 失败 $fail"
if (( fail > 0 )); then
  print -u2 -r -- '[FAIL] Smoke 测试未通过'
  exit 1
fi
print -r -- '[OK] 所有 Smoke 测试通过！'
