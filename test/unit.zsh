#!/usr/bin/env zsh
# 纯逻辑/ mock 单元测试：不依赖 Homebrew 工具链、真实 secrets 或交互终端，可供 CI 运行。
set -eu
set -o pipefail

ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"
source "$ZDOTDIR/lib/init-cache.zsh"
source "$ZDOTDIR/lib/env-hooks.zsh"
source "$ZDOTDIR/functions.zsh"

pass=0 fail=0
ok() { print -r -- "[OK]   $1"; pass=$(( pass + 1 )) }
bad() { print -u2 -r -- "[FAIL] $1"; fail=$(( fail + 1 )) }

tmp=$(command mktemp -d "${TMPDIR:-/tmp}/zsh-unit.XXXXXX")
unit_pids=()
unit_cleanup() {
  local p
  for p in "${unit_pids[@]}"; do command kill -9 "$p" 2>/dev/null || true; done
  for p in "${unit_pids[@]}"; do wait "$p" 2>/dev/null || true; done
  command rm -rf -- "$tmp"
}
trap 'unit_cleanup' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

zmodload -F zsh/stat b:zstat 2>/dev/null || true

# 私有目录创建使用 umask 077（用 stub 记录 umask，避免文件系统/沙箱权限差异）。
command mkdir -p "$tmp/mkdirbin"
command cat > "$tmp/mkdirbin/mkdir" <<'EOF'
#!/bin/sh
umask >> "$UNIT_UMASK_LOG"
exec /bin/mkdir "$@"
EOF
command chmod +x "$tmp/mkdirbin/mkdir"
export UNIT_UMASK_LOG="$tmp/umask.log"
path=("$tmp/mkdirbin" $path)
export PATH
_zsh_mkdir_private "$tmp/private"
umask_seen=$(command cat "$UNIT_UMASK_LOG" 2>/dev/null || true)
if [[ "$umask_seen" == 0077 ]]; then
  ok '_zsh_mkdir_private 使用 umask 077'
else
  bad "_zsh_mkdir_private umask 异常 → $umask_seen"
fi
_zsh_ensure_private_dir "$tmp/private"
st=()
zstat -A st +mode -- "$tmp/private" 2>/dev/null || true
if (( (st[1] & 8#777) == 8#700 )); then
  ok '_zsh_ensure_private_dir 确保目录权限 700'
else
  bad "_zsh_ensure_private_dir 权限异常 → $st[1]"
fi

# PATH 保序清洗：前置目录保留，不存在目录被剔除，基础目录补齐。
command mkdir -p "$tmp/prefer"
path=("$tmp/prefer" /usr/bin /bin "$tmp/does-not-exist")
_zsh_path_reset
if [[ "${path[1]}" == "$tmp/prefer" && "${path[(Ie)$tmp/does-not-exist]}" == 0 &&
      "${path[(Ie)/usr/bin]}" != 0 && "${path[(Ie)/bin]}" != 0 ]]; then
  ok '_zsh_path_reset 保序、过滤不存在目录并补齐基础目录'
else
  bad "_zsh_path_reset 异常 → ${(j: :)path}"
fi

# 缓存 key 随过滤钩子体变化，且参数边界不会被 $* 抹平。
_ZSH_INIT_CACHE_FILTER=_unit_filter
_unit_filter() { print a; }  # shuck: ignore=C063 # 单元测试刻意覆盖函数/子 shell 路径，REPLY 为项目标量输出约定
_zsh_init_cache_key printf 'a b' c
key1=$REPLY  # shuck: ignore=C156 # 单元测试刻意覆盖函数/子 shell 路径，REPLY 为项目标量输出约定
_unit_filter() { print b; }
_zsh_init_cache_key printf 'a b' c
key2=$REPLY
_zsh_init_cache_key printf a 'b c'
key3=$REPLY
unset _ZSH_INIT_CACHE_FILTER
unfunction _unit_filter
if [[ -n "$key1" && "$key1" != "$key2" && "$key1" != "$key3" ]]; then
  ok 'init 缓存 key 随钩子体与参数边界变化'
else
  bad "init 缓存 key 未正确区分 → $key1 / $key2 / $key3"
fi

# mise 降级路径必须过滤 PATH 快照，同时保留非 PATH 环境变量。
command mkdir -p "$tmp/misebin"
command cat > "$tmp/misebin/mise" <<'EOF'
#!/bin/sh
printf "export PATH='/bad/path'\n"
printf "export __MISE_ORIG_PATH='/bad/orig'\n"
printf 'export UNIT_MISE_OK=1\n'
EOF
command chmod +x "$tmp/misebin/mise"
UNIT_MISE_OK=0
export __MISE_ORIG_PATH=keep
path=("$tmp/misebin" $path)
export PATH
orig_path="$PATH"
_zsh_mise_activate_filtered
if [[ "$PATH" == "$orig_path" && "$__MISE_ORIG_PATH" == keep && "$UNIT_MISE_OK" == 1 ]]; then
  ok 'mise fallback 过滤 PATH 快照并保留其他环境变量'
else
  bad "mise fallback 异常 → PATH=$PATH orig=$__MISE_ORIG_PATH ok=${UNIT_MISE_OK:-0}"
fi
unset UNIT_MISE_OK __MISE_ORIG_PATH

# ps 失败且无输出时，存活判定回退 kill -0。
command mkdir -p "$tmp/psfail"
printf '#!/bin/sh\nexit 1\n' > "$tmp/psfail/ps"
command chmod +x "$tmp/psfail/ps"
command sleep 30 & unit_pid=$!
unit_pids+=("$unit_pid")
fallback_out=$( ( path=("$tmp/psfail" $path); reply=(); _zsh_running_pids "$unit_pid"; print -r -- "${reply[*]}" ) 2>/dev/null)  # shuck: ignore=C150 # 单元测试刻意覆盖函数/子 shell 路径，REPLY 为项目标量输出约定
if [[ "$fallback_out" == "$unit_pid" ]]; then
  ok 'ps 失败时 _zsh_running_pids 回退 kill -0'
else
  bad "_zsh_running_pids 回退异常 → $fallback_out"
fi
command kill -9 "$unit_pid" 2>/dev/null || true
wait "$unit_pid" 2>/dev/null || true
unit_pids=()

# 超时配置接受非负整数，拒绝非法值。
ZSH_KILL_TIMEOUT_MS=123
_zsh_kill_timeout_ms
timeout_ok=$REPLY
ZSH_KILL_TIMEOUT_MS=abc
timeout_rc=0
_zsh_kill_timeout_ms >/dev/null 2>&1 || timeout_rc=$?
unset ZSH_KILL_TIMEOUT_MS
if [[ "$timeout_ok" == 123 && "$timeout_rc" == 2 ]]; then
  ok '_zsh_kill_timeout_ms 校验合法/非法输入'
else
  bad "_zsh_kill_timeout_ms 异常 → ok=$timeout_ok rc=$timeout_rc"
fi

# conf 的 preview/open 共用守卫：敏感路径禁用，普通路径正常调用。
command mkdir -p "$tmp/confbin" "$tmp/zsh-secrets"
command cat > "$tmp/confbin/bat" <<'EOF'
#!/bin/sh
printf 'BAT %s\n' "$*"
printf 'bat %s\n' "$*" >> "$UNIT_LOG"
EOF
command cat > "$tmp/confbin/open" <<'EOF'
#!/bin/sh
printf 'open %s\n' "$*" >> "$UNIT_LOG"
EOF
command chmod +x "$tmp/confbin/bat" "$tmp/confbin/open"
printf 'SECRET\n' > "$tmp/zsh-secrets/secrets.zsh"
printf 'PLAIN\n' > "$tmp/plain.conf"
export UNIT_LOG="$tmp/conf.log"
path=("$tmp/confbin" $path)  # shuck: ignore=C155 # 单元测试刻意覆盖函数/子 shell 路径，REPLY 为项目标量输出约定
export PATH
_conf_no_preview_patterns
_conf_fzf_cmd preview "${reply[@]}"
preview_cmd=$REPLY
_conf_fzf_cmd open "${reply[@]}"
open_cmd=$REPLY
quoted_secret="'$tmp/zsh-secrets/secrets.zsh'"
quoted_plain="'$tmp/plain.conf'"
secret_preview=$(/bin/zsh -c "${preview_cmd//\{\}/$quoted_secret}" 2>&1)
plain_preview=$(/bin/zsh -c "${preview_cmd//\{\}/$quoted_plain}" 2>&1)
/bin/zsh -c "${open_cmd//\{\}/$quoted_secret}" >/dev/null 2>&1 || true
/bin/zsh -c "${open_cmd//\{\}/$quoted_plain}" >/dev/null 2>&1 || true
conf_log=$(command cat "$UNIT_LOG" 2>/dev/null || true)
if [[ "$secret_preview" == *禁用预览* && -n "$plain_preview" &&
      "$conf_log" == *"bat "* && "$conf_log" == *"open "* &&
      "$conf_log" != *"secrets.zsh"* ]]; then
  ok 'conf 守卫禁用敏感路径 preview/open，普通路径正常'
else
  bad "conf 守卫异常 → secret_preview=$secret_preview log=$conf_log"
fi

# 暂存区安全护栏：非交互环境超过 200 文件时拒绝。
command mkdir -p "$tmp/repo"
stage_rc=0
(
  cd "$tmp/repo" || exit 1
  git init -q
  for i in {1..201}; do print -r -- x > "f$i"; done
  git add -A
  _git_confirm_staged_safety '自动提交' >"$tmp/stage.out" 2>&1
) || stage_rc=$?
stage_out=$(command cat "$tmp/stage.out" 2>/dev/null || true)
if (( stage_rc != 0 )) && [[ "$stage_out" == *"已暂存 201 个文件"* ]]; then
  ok 'Git 暂存安全护栏在非交互环境拒绝大批量提交'
else
  bad "Git 暂存护栏异常 → rc=$stage_rc out=$stage_out"
fi

# 危险函数在非交互环境必须拒绝执行。
danger_rc=0
(
  cd "$tmp/repo" || exit 1
  gclean >/dev/null 2>&1
) || danger_rc=$?
if (( danger_rc != 0 )) && [[ -f "$tmp/repo/f1" ]]; then
  ok '危险函数在非交互环境拒绝执行'
else
  bad "危险函数未拒绝 → rc=$danger_rc"
fi

# compaudit 能区分安全与不安全 fpath。
autoload -Uz compaudit
orig_fpath=("${fpath[@]}")
command mkdir -p "$tmp/fpath-safe" "$tmp/fpath-bad"
command chmod 755 "$tmp/fpath-safe"
command chmod 777 "$tmp/fpath-bad"
fpath=("$tmp/fpath-safe" "${orig_fpath[@]}")
safe_audit=$(compaudit 2>/dev/null || true)
fpath=("$tmp/fpath-bad" "${orig_fpath[@]}")
bad_audit=$(compaudit 2>/dev/null || true)
if [[ -z "$safe_audit" && -n "$bad_audit" ]]; then
  ok 'compaudit 正确区分安全/不安全 fpath'
else
  bad "compaudit 异常 → safe=$safe_audit bad=$bad_audit"
fi

# 安装门禁与插件锁定静态一致性。
if command grep -q 'mise run lint' "$ZDOTDIR/install.sh" &&
   command grep -q 'rumdl check' "$ZDOTDIR/mise.toml"; then
  ok '安装脚本运行完整 lint 门禁'
else
  bad '安装脚本未运行完整 lint 门禁'
fi
source "$ZDOTDIR/lib/plugins.zsh"
pin_bad=()
for repo sha in "${(@kv)_ZSH_PLUGIN_PINS}"; do
  line_no=$(command grep -n "zinit light $repo" "$ZDOTDIR/lib/plugins.zsh" | command cut -d: -f1)
  [[ -n "$line_no" ]] || { pin_bad+=("$repo:missing"); continue }
  prev_line=$(command sed -n "$(( line_no - 1 ))p" "$ZDOTDIR/lib/plugins.zsh")
  [[ "$prev_line" == *"ver'$sha'"* ]] || pin_bad+=("$repo:sha")
done
if (( ${#pin_bad} == 0 )); then
  ok '全部插件 pin 与加载项一致'
else
  bad "插件 pin 不一致 → ${(j: :)pin_bad}"
fi

print -r -- ''
print -r -- "通过 $pass · 失败 $fail"
(( fail == 0 ))
