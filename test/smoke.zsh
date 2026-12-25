#!/usr/bin/env zsh
# 配置冒烟测试：ZDOTDIR=$PWD zsh test/smoke.zsh
# 隔离原则：所有状态（HISTFILE）与缓存均指向独立临时目录，不写真实历史或真实缓存。

set -eu

ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/.zshenv"

pass=0 fail=0
# 不用 (( pass++ ))：pass 为 0 时返回非零，set -e 会直接终止。
ok()  { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad() { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }

# 真实历史文件指纹：测试结束后对比，确保测试零污染。
real_hist="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
real_hist_before=
if [[ -f "$real_hist" ]]; then
  real_hist_before=$(command shasum -a 256 -- "$real_hist" 2>/dev/null || true)
fi

# 测试临时目录：ftmp 放文件与 XDG_STATE_HOME，tcache 放 XDG_CACHE_HOME。
tmp_base="${TMPDIR:-/tmp}"
ftmp=$(command mktemp -d "${tmp_base%/}/zsh-smoke.XXXXXX")
tcache=$(command mktemp -d "${tmp_base%/}/zsh-smoke-cache.XXXXXX")
tstate="$ftmp/state"
command mkdir -p "$tstate"
trap 'command rm -rf -- "$ftmp" "$tcache"' EXIT

# 统一的干净环境：隔离 STATE（历史）与 CACHE（zcompdump/init 缓存）；
# 保留 DATA/CONFIG 以复用已安装的 zinit 插件、mise 运行时与全局 mise 配置（只读使用，不重装）。
clean_env=(
  env -i
  HOME="$HOME"
  ZDOTDIR="$ZDOTDIR"
  XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
  XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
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
if [[ "$empty_env" == 'nvim|Y' ]]; then
  ok '.zshenv 在空 PATH 下仍能完成环境兜底'
else
  bad ".zshenv 空 PATH 环境异常 → ${empty_env:-无输出}"
fi

startup_stderr=$("${clean_env[@]}" /bin/zsh -i -c exit 2>&1)
if [[ -z "$startup_stderr" ]]; then
  ok '交互启动无 stderr 输出'
else
  bad "交互启动有输出 → $startup_stderr"
fi

# 外部 ZDOTDIR 被终端集成改写时，仓库路径 ZSH_CONF_DIR 与 STARSHIP_CONFIG 仍正确解析
foreign_zd=$(cd /tmp && ZDOTDIR=/tmp/nonexistent-zdotdir XDG_CONFIG_HOME="$HOME/.config" /bin/zsh -c \
  'source ~/.zshenv; print -r -- "$ZSH_CONF_DIR|$ZDOTDIR|$([[ -f $STARSHIP_CONFIG ]] && echo Y || echo N)"' 2>&1)
if [[ "$foreign_zd" == "$ZDOTDIR|$ZDOTDIR|Y" ]]; then
  ok '外部 ZDOTDIR 干扰下 ZSH_CONF_DIR 与 STARSHIP_CONFIG 仍解析到真实仓库'
else
  bad "ZSH_CONF_DIR 未随真实路径固化 → $foreign_zd"
fi

# ── 仓库文件与语法 ──
files=(.zshenv .zshrc starship.toml functions.zsh gitignore.template mise/config.toml
  lib/init-cache.zsh lib/core.zsh lib/completion.zsh lib/plugins.zsh lib/abbr.zsh
  lib/env-hooks.zsh lib/tools.zsh lib/ysu-abbr.zsh)
missing=()
for f in $files; do [[ -r "$ZDOTDIR/$f" ]] || missing+=("$f"); done
if (( $#missing )); then
  bad "缺少文件：${(j:, :)missing}"
else
  ok "关键文件齐全（${#files} 个）"
fi

stale=(.zprofile aliases.zsh .p10k.zsh lib/tools lib/prompt.zsh lib/keybindings.zsh lib/hooks.zsh)
leftover=()
for f in $stale; do [[ -e "$ZDOTDIR/$f" ]] && leftover+=("$f"); done
if (( $#leftover )); then
  bad "残留文件仍在：${(j:, :)leftover}"
else
  ok "无残留文件（${#stale} 项）"
fi

syntax=()
for f in "$ZDOTDIR"/.zshenv "$ZDOTDIR"/.zshrc "$ZDOTDIR"/functions.zsh "$ZDOTDIR"/lib/*.zsh "$ZDOTDIR"/install.sh; do
  zsh -n "$f" 2>/dev/null || syntax+=("${f:t}")
done
if (( $#syntax )); then
  bad "语法错误：${(j:, :)syntax}"
else
  ok '全部 zsh 文件语法正确'
fi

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
if (( $#extra )); then
  bad "家目录存在多余入口：${(j:, :)extra}"
else
  ok '家目录无多余入口'
fi

if [[ -L "$HOME/.config/mise/config.toml" && "$HOME/.config/mise/config.toml" -ef "$ZDOTDIR/mise/config.toml" ]]; then
  ok '全局 mise/config.toml 已软链纳入仓库'
else
  bad '全局 mise/config.toml 未软链到仓库'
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
  if [[ "$out" == 'P|nvim|Y|Y' ]]; then
    ok "$name shell：EDITOR/PATH/fpath 均正确"
  else
    bad "$name shell 环境异常 → ${out:-无输出}"
  fi
done

# PATH 不含 zinit polaris 前缀，且无重复项（mise/carapace 动态注入的未来工具 bin 目录允许尚未创建）
path_check=$(clean_zsh -i '
bad_p=()
for d in "${path[@]}"; do
  [[ "$d" == */polaris/* ]] && bad_p+=("$d")
done
u_path=(${(u)path})
if (( ${#bad_p} )); then
  print -r -- "POLARIS:${(j:,:)bad_p}"
elif (( ${#path} != ${#u_path} )); then
  print -r -- "DUP"
else
  print -r -- "OK"
fi')
if [[ "$path_check" == OK ]]; then
  ok 'PATH 不含 zinit polaris 且无重复目录'
else
  bad "PATH 含异常或重复目录 → $path_check"
fi

# _zsh_path_reset 保序：local.zsh 等前置的目录必须保持优先，不能被降级到 /opt/homebrew/bin 之后
command mkdir -p "$ftmp/prefer"
reset_out=$(clean_zsh '' 'd="'"$ftmp/prefer"'"; path=("$d" $path); _zsh_path_reset; print -r -- "${path[1]}|${path[(Ie)$d]}"')
if [[ "$reset_out" == "$ftmp/prefer|1" ]]; then
  ok '_zsh_path_reset 保序：前置目录仍居首位（local.zsh 优先不被降级）'
else
  bad "_zsh_path_reset 破坏了前置顺序 → ${reset_out:-无输出}"
fi

# ── 密钥分层：非交互不携带，交互 shell 加载 ──
noninteractive_key=$("${clean_env[@]}" /bin/zsh -c 'print -r -- "${TAVILY_API_KEY:+SET}"')
if [[ -z "$noninteractive_key" ]]; then
  ok '非交互 zsh 脚本不携带密钥环境变量'
else
  bad '非交互 zsh 脚本中出现了密钥变量（密钥不应放在 .zshenv/local.zsh）'
fi

# ── 交互 shell 状态（精确数组计数，杜绝 ${#arr[(I)...]} 无匹配返回 "0" 求长度得 1 的假阳性）──
stateprobe='
mise_h=(${(M)chpwd_functions:#_mise_hook_chpwd})
zoxide_h=(${(M)chpwd_functions:#__zoxide_hook})
direnv_h=(${(M)precmd_functions:#_direnv_hook})
title_h=(${(M)precmd_functions:#_zsh_set_title})
fields=(
  S
  "${#mise_h}"
  "${#direnv_h}"
  "${#zoxide_h}"
  "${STARSHIP_SHELL:-NONE}"
  "${+functions[prompt_starship_precmd]}"
  "${#title_h}"
  "$(bindkey "^[1" 2>/dev/null)"
  "$(bindkey "^A" 2>/dev/null)"
  "${JAVA_HOME:-NONE}"
  "${HISTFILE}"
)
print -r -- "${(j:|:)fields}"
'
IFS='|' read -r _ s_mise s_direnv s_zoxide s_shell s_prompt s_title s_alt s_ctrla s_java s_hist <<<"$(clean_zsh -i "$stateprobe")"
state_bad=0
[[ "$s_mise" == 1 ]] || { bad "mise chpwd hook 数量异常（$s_mise，应为 1）"; state_bad=1; }
[[ "$s_direnv" -ge 1 ]] || { bad "direnv precmd hook 未注册（$s_direnv）"; state_bad=1; }
[[ "$s_zoxide" == 1 ]] || { bad "zoxide 初始化次数异常（$s_zoxide，应为 1）"; state_bad=1; }
if [[ "$s_shell" != zsh || "$s_prompt" != 1 ]]; then
  bad "starship 未接管提示符（shell=$s_shell prompt=$s_prompt）"
  state_bad=1
fi
[[ "$s_title" == 1 ]] || { bad "标签标题 precmd 钩子未注册（$s_title）"; state_bad=1; }
[[ "$s_alt" == *dirs_jump_1* ]] || { bad "Alt+1 未绑定 dirs_jump_1 → ${s_alt:-空}"; state_bad=1; }
[[ "$s_ctrla" == *beginning-of-line* ]] || { bad "Ctrl+A 未绑定 beginning-of-line → ${s_ctrla:-空}"; state_bad=1; }
[[ "$s_java" == "$HOME/.local/share/mise/installs/java/"* ]] || { bad "zsh -i -c 下 JAVA_HOME 未就绪 → $s_java"; state_bad=1; }
[[ "$s_hist" == "$tstate/zsh/history" ]] || { bad "测试 HISTFILE 未隔离到沙箱 → $s_hist"; state_bad=1; }
(( state_bad )) || ok '交互 shell（含 -i -c）：mise/direnv/zoxide hooks 精确计数、JAVA_HOME 与键位全部正确'

# Alt+1~9 语义：PUSHD_MINUS 下必须用 cd -N（与 dirs -v 编号一致），用 cd +N 会从栈底取导致错位
jump_src=$(clean_zsh -i 'print -r -- "$functions[dirs_jump_3]"')
if [[ "$jump_src" == *"BUFFER='cd -3'"* ]]; then
  ok 'Alt+N 目录栈跳转与 dirs -v 编号一致（cd -N，兼容 PUSHD_MINUS）'
else
  bad "Alt+N 跳转语义错误 → ${jump_src:-无输出}"
fi

# 密钥在交互 shell 中从外部 secrets.zsh 正常加载
if [[ -r "$HOME/.config/zsh-secrets/secrets.zsh" ]]; then
  ik=$(clean_zsh -i 'print -r -- "${TAVILY_API_KEY:+SET}"')
  [[ "$ik" == SET ]] && ok '交互 shell 已从外部 secrets.zsh 加载密钥' || bad '交互 shell 未加载外部 secrets.zsh 中的密钥'
fi

if [[ "$(clean_zsh -i 'whence -w log')" == 'log: command' ]]; then
  ok '交互 shell 的 log 未被 zsh 内建遮蔽'
else
  bad 'log 仍是 zsh 内建（检查 lib/core.zsh 的 disable log）'
fi

cachedir="$tcache/zsh/init"
if [[ -r "$cachedir/starship.zsh" && -r "$cachedir/zoxide.zsh" && -r "$cachedir/tv.zsh" ]]; then
  ok '工具 init 缓存已生成到测试缓存目录（starship/zoxide/tv）'
else
  bad '工具 init 缓存未生成'
fi

if STARSHIP_CONFIG="$ZDOTDIR/starship.toml" starship prompt >/dev/null 2>&1; then
  ok 'starship.toml 可被解析'
else
  bad 'starship.toml 解析失败（starship prompt 返回非零）'
fi

# 真实提示符渲染：PROMPT_SUBST 必须开启，且展开后不能残留字面 $(/.../starship prompt ...)
prompt_render=$(clean_zsh -i '[[ -o promptsubst ]] || print -r -- "NO_PROMPTSUBST"; print -P -r -- "$PROMPT"' 2>/dev/null)
if [[ "$prompt_render" == *NO_PROMPTSUBST* ]]; then
  bad 'PROMPT_SUBST 未开启（提示符会原样显示 starship 命令字符串）'
elif [[ -n "$prompt_render" && "$prompt_render" != *"starship prompt"* ]]; then
  ok 'starship 提示符可正常渲染（PROMPT_SUBST 开启且 $(...) 已展开）'
else
  bad "starship 提示符渲染异常 → $prompt_render"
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
  ok 'functions.zsh 关键函数齐全'
fi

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

print -r -- x > "$ftmp/a"
if b=$(bak "$ftmp/a") && [[ -f "$b" && -f "$ftmp/a" ]]; then
  ok 'bak 创建时间戳备份'
else
  bad 'bak 备份失败'
fi
if bak "$ftmp/missing" >/dev/null 2>&1; then
  bad 'bak 对不存在的文件应返回非零'
else
  ok 'bak 对不存在的文件返回非零'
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

# extract 失败路径必须返回非零：文件不存在 / 未知扩展名 / 损坏的压缩包；同时支持 .tar.xz
# 注：损坏包测试在独立子目录里运行——macOS bsdtar 对非 gzip 文本可能回退按 mtree 解析并创建条目文件，
# 必须在子目录内隔离，避免向仓库目录写入意外文件。
command mkdir -p "$ftmp/junk"
print -r -- not-a-gzip > "$ftmp/bad.tar.gz"
print -r -- data > "$ftmp/file.unknownext"
ex_missing_rc=0; extract "$ftmp/missing.gz" >/dev/null 2>&1 || ex_missing_rc=$?
ex_unknown_rc=0; (cd "$ftmp/junk" && extract "$ftmp/file.unknownext") >/dev/null 2>&1 || ex_unknown_rc=$?
ex_corrupt_rc=0; (cd "$ftmp/junk" && extract "$ftmp/bad.tar.gz") >/dev/null 2>&1 || ex_corrupt_rc=$?
command mkdir -p "$ftmp/xz_out" && (cd "$ftmp" && tar cJf xz_src.tar.xz src 2>/dev/null) && \
  (cd "$ftmp/xz_out" && extract ../xz_src.tar.xz >/dev/null 2>&1) || ex_corrupt_rc=1
if (( ex_missing_rc != 0 && ex_unknown_rc != 0 && ex_corrupt_rc != 0 )) && [[ -f "$ftmp/xz_out/src/f" ]]; then
  ok 'extract 对缺失/未知格式/损坏包返回非零，且支持 tar.xz'
else
  bad "extract 返回码或 tar.xz 异常 → missing=$ex_missing_rc unknown=$ex_unknown_rc corrupt=$ex_corrupt_rc"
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

# up 不自动跑测试，且跳过 ver pin 的插件（只对未 pin 的视觉插件跑 zinit update）
if [[ "$functions[up]" != *smoke* && "$functions[up]" == *"zinit update --parallel --no-pager Aloxaf/fzf-tab"* ]]; then
  ok 'up 不调用 smoke 且不更新 ver pin 插件'
else
  bad 'up 实现与约定不符（应不含 smoke、仅更新指定未 pin 插件）'
fi

# gprune-local 默认以 main 为基准而非当前 HEAD：站在未合并 feature 分支上也不误删 main 未合并的分支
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
if (( gp_ok )); then
  ok 'gprune-local 以 main 为基准（未合并分支不误删、当前分支保留）'
else
  bad 'gprune-local 基准语义异常'
fi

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

# ginit 大文件提示不得误报：>200 文件但无大文件时，非交互拒绝文案不应出现 "50MB"
# 201 个文件 + ginit 自动生成的 .gitignore = 202 个暂存文件
command mkdir -p "$ftmp/bigrepo"
for _gi in {1..201}; do print -r -- x > "$ftmp/bigrepo/f$_gi"; done
big_rc=0
big_err=$(cd "$ftmp/bigrepo" && ginit 2>&1) || big_rc=$?
if (( big_rc != 0 )) && [[ "$big_err" == *"已暂存 202 个文件"* && "$big_err" != *"50MB"* ]]; then
  ok 'ginit 非交互拦截 >200 文件，且无误报大文件提示'
else
  bad "ginit 拦截/提示异常 → rc=$big_rc msg=${big_err:-无输出}"
fi

# pk 安全性回归：mock lsof 模拟“监听进程 + 外连到该端口的客户端进程”两个真实 sleep 进程。
# 若 pk 未传 -sTCP:LISTEN，mock lsof 会把客户端 PID 也返回，测试能立刻抓到误杀。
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

# 注意：用 kill -0 探测存活，不用 ps（部分沙箱环境禁止执行 ps；sleep 0.3 前台命令会触发 zsh 回收已退出的子进程）。
command sleep 30 & listen_pid=$!
command sleep 30 & client_pid=$!
export MOCK_LISTEN_PID=$listen_pid MOCK_CLIENT_PID=$client_pid
pk_sub_rc=0
(path=("$mockbin" $path); export PATH; PK_YES=1 pk 18080 >/dev/null 2>&1) || pk_sub_rc=$?
sleep 0.3
pk_ok=1
if kill -0 "$listen_pid" 2>/dev/null; then { bad 'pk 未能结束监听进程'; pk_ok=0; } fi
if ! kill -0 "$client_pid" 2>/dev/null; then { bad 'pk 误杀了非监听的外部连接客户端进程'; pk_ok=0; } fi
# 参数边界：非数字、0、超 65535 端口均应返回 2 且不触发 kill
for bad_port in abc 0 99999; do
  pk_bad_rc=0
  (path=("$mockbin" $path); export PATH; PK_YES=1 pk "$bad_port" >/dev/null 2>&1) || pk_bad_rc=$?
  (( pk_bad_rc == 2 )) || { bad "pk 对非法端口 $bad_port 未返回 2（得到 $pk_bad_rc）"; pk_ok=0; }
done
command kill -9 "$listen_pid" "$client_pid" 2>/dev/null || true
wait "$listen_pid" "$client_pid" 2>/dev/null || true
unset MOCK_LISTEN_PID MOCK_CLIENT_PID
(( pk_ok && pk_sub_rc == 0 )) && ok 'pk 只结束 TCP LISTEN 监听进程，不误伤客户端连接，且拒绝非法端口'

# ── abbr（同步插件，直接在交互 -c 中验证）──
# 键名经过 ${(qqq)} 编码，查找必须写成 ABBR[...${(qqq)n}]。
abbr_required=(cc gs ghr rgf yaml wg grmx grbi gup ls cat vfn ghpr jqj gr dco fdh xpatch dcl dcup)
abbr_probe="
miss=()
for n in ${abbr_required}; do
  [[ -n \${(Q)ABBR_REGULAR_SESSION_ABBREVIATIONS[\${(qqq)n}]} ]] || miss+=(\$n)
done
print -r -- \"A|\${#ABBR_REGULAR_SESSION_ABBREVIATIONS}|\${miss:-NONE}\"
"
abbr_out=$(clean_zsh -i "$abbr_probe" | grep -oE 'A\|[0-9]+\|[A-Za-z ]*' | tail -1)
if [[ "$abbr_out" == A\|*\|NONE ]]; then
  ok "abbr 已注册，关键缩写均生效（$abbr_out）"
elif [[ "$abbr_out" == A\|* ]]; then
  bad "以下缩写未注册：$abbr_out"
else
  bad "abbr 未注册（插件未加载或初始化失败）→ ${abbr_out:-无输出}"
fi

expand_out=$(clean_zsh -i 'abbr expand gs; abbr expand reload')
if [[ "$expand_out" == $'git status --short --branch\nexec zsh' ]]; then
  ok 'abbr 展开结果正确（session 字典兼容）'
else
  bad "abbr 展开异常 → ${expand_out:-无输出}"
fi

# 用户文件持久化必须关闭，确保 lib/abbr.zsh 是唯一来源（指向只读普通空文件而非 /dev/null）。
user_file=$(clean_zsh -i 'print -r -- "${ABBR_USER_ABBREVIATIONS_FILE:-UNSET}"')
real_uf="$HOME/.local/state/zsh/abbr-empty-user"
if [[ "$user_file" == "$tstate/zsh/abbr-empty-user" && -f "$user_file" && ! -s "$user_file" && \
      -f "$real_uf" && ! -s "$real_uf" && ! -w "$real_uf" ]]; then
  ok 'zsh-abbr 用户持久化指向只读空普通文件（唯一来源为 abbr.zsh，无 -f 误判开销）'
else
  bad "zsh-abbr 持久化文件未正确禁用 → user_file=$user_file real_uf_exists=$([[ -f $real_uf ]] && print Y || print N)"
fi

# 首次创建（如被删除后重建）也必须立即为只读，否则可写窗口内 abbr add 会写入第二事实来源
if [[ -f "$tstate/zsh/abbr-empty-user" && ! -w "$tstate/zsh/abbr-empty-user" ]]; then
  ok '隔离 state 中重建的 abbr-empty-user 自动为只读（444）'
else
  bad "重建的 abbr-empty-user 可写或缺失 → $(ls -l "$tstate/zsh/abbr-empty-user" 2>&1)"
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
guard_out=$(clean_zsh -i "$abbr_guard")
guard_lines=( ${(f)guard_out} )
if [[ "${guard_lines[1]}" == 'C|NONE' ]]; then
  ok '缩写未与未约定命令同名'
else
  bad "缩写与命令同名 → ${guard_lines[1]#C|}"
fi
if [[ "${guard_lines[2]}" == 'D|NONE' ]]; then
  ok '缩写无重复展开结果'
else
  bad "缩写重复展开 → ${guard_lines[2]#D|}"
fi

# YSU-abbr 防自指与提醒逻辑：模拟用缩写展开后的 preexec 不提醒、手敲完整命令则提醒。
ysu_out=$(clean_zsh -i '
msg=()
ysu_message() { msg+=("$2→$3") }
_yshu_test_key=gs
# 模拟从 abbr 展开而来
_ysu_abbr_from="gs -s"
_ysu_abbr_preexec "git status --short --branch -s"
after_abbr=${#msg}
# 模拟手敲完整命令
_ysu_abbr_from=""
_ysu_abbr_preexec "git status --short --branch"
after_manual=${#msg}
print -r -- "Y|$after_abbr|$after_manual|${msg[1]:-NONE}"')
if [[ "$ysu_out" == 'Y|0|1|'*'→gs' ]]; then
  ok 'YSU-abbr 提醒与防自指逻辑正确'
else
  bad "YSU-abbr 行为异常 → $ysu_out"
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
  ok '工具链齐全'
fi

# ── 补全引擎与历史选项 ──
carapace_comp=$(clean_zsh -i 'print -r -- "${_comps[uv]:-NONE}|${_comps[kubectl]:-NONE}"')
if [[ "$carapace_comp" == '_carapace_completer|_carapace_completer' ]]; then
  ok 'carapace 已初始化：uv/kubectl 补全已接管'
else
  bad "carapace 补全缺失 → $carapace_comp（检查 completion.zsh 的 carapace 初始化）"
fi

histopts=$(clean_zsh -i 'setopt | command grep -oE "histsavenodups|histignorealldups|sharehistory" | sort')
if [[ "$histopts" == $'histsavenodups\nsharehistory' ]]; then
  ok '历史去重选项正确（SAVE_NO_DUPS + SHARE_HISTORY，无 IGNORE_ALL_DUPS）'
else
  bad "历史选项异常 → ${${(f)histopts}:-无}"
fi

# ── 真实历史零污染自检 ──
real_hist_after=
if [[ -f "$real_hist" ]]; then
  real_hist_after=$(command shasum -a 256 -- "$real_hist" 2>/dev/null || true)
fi
if [[ "$real_hist_before" == "$real_hist_after" ]]; then
  ok '测试全程未改动真实历史文件'
else
  bad '测试改动了真实历史文件（隔离失效）'
fi

# ── 汇总 ──
print -r -- ''
print -r -- "通过 $pass · 失败 $fail"
if (( fail > 0 )); then
  print -u2 -r -- '[FAIL] Smoke 测试未通过'
  exit 1
fi
print -r -- '[OK] 所有 Smoke 测试通过！'
