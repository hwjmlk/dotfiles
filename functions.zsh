# ~/.config/zsh/functions.zsh —— 个人函数集合。
# 函数统一用 emulate -L zsh 隔离用户选项（KSH_ARRAYS 等）。

# ── 内部 helper ──

# TTY 交互确认：返回 0 表示确认；非 TTY 一律返回 1（fail-closed）。
_zsh_confirm() {
  emulate -L zsh
  local prompt="$1" ans
  [[ -t 0 && -t 1 ]] || return 1
  print -rn -- "$prompt" >/dev/tty 2>/dev/null || return 1
  read -r ans </dev/tty || return 1
  ans=${ans//$'\r'/}
  [[ "$ans" == [yY] || "$ans" == [yY][eE][sS] ]]
}

# 执行危险命令前的通用确认：非 TTY 一律拒绝，确认后原样执行命令。
_zsh_run_confirmed() {
  emulate -L zsh
  local prompt="$1"
  shift
  _zsh_confirm "$prompt" || return 1
  command "$@"
}

# 清洗 PID 列表（每行一个）：剔除空行、当前 shell 与父进程，输出空格分隔。
_zsh_filter_pids() {
  emulate -L zsh
  local raw="$1"
  local -a pids=( ${(f)raw} )
  pids=( ${(@)pids:#} )
  pids=( ${(@)pids:#$$} )
  pids=( ${(@)pids:#$PPID} )
  print -r -- "${(j: :)pids}"
}

# ── 目录 ──

# 平级创建给定目录（多个参数时不做嵌套）并进入最后一个目录。
take() {
  emulate -L zsh
  (( $# )) || { print -u2 -- '用法：take <目录>...'; return 2 }
  command mkdir -p -- "$@" && cd -- "${@:$#}"
}

# yazi 目录浏览：退出后 shell 跟随 yazi 所在目录；无参直接打开，目录直接打开，否则走 zoxide 查询。
y() {
  emulate -L zsh
  (( $# <= 1 )) || { print -u2 -- '用法：y [目录或 zoxide 查询]'; return 2 }
  local tmp cwd target
  tmp=$(command mktemp "${TMPDIR:-/tmp}/yazi-cwd.XXXXXX") || return 1
  if (( $# == 1 )); then
    if [[ -d "$1" ]]; then
      target="$1"
    else
      target=$(command zoxide query -- "$1") || { command rm -f -- "$tmp"; return 1 }
    fi
  fi
  # target 未设置或为空时 :+ 不展开，保证无参调用不会多传一个空目录参数
  command yazi ${target:+"$target"} --cwd-file="$tmp"
  local rc=$?
  cwd=
  IFS= read -r cwd < "$tmp" || true
  command rm -f -- "$tmp"
  (( rc == 0 )) || return $rc
  if [[ -n "$cwd" && "$cwd" != "$PWD" && -d "$cwd" ]]; then
    builtin cd -- "$cwd"
  fi
}

# ── 常用配置文件 ──

# 收集可用配置文件并写入 $reply 数组：仓库内按规则派生，工具配置走白名单，
# local.zsh 可用 CONF_EXTRA_FILES=(...) 追加（写展开后的绝对路径，如 "$HOME/..."）。
_conf_candidate_files() {
  emulate -L zsh
  local f
  local -a files=(
    "$ZSH_CONF_DIR"/.zshenv "$ZSH_CONF_DIR"/.zshrc
    "$ZSH_CONF_DIR"/*.zsh(N) "$ZSH_CONF_DIR"/lib/*.zsh(N)
    "$ZSH_CONF_DIR"/*.toml(N) "$ZSH_CONF_DIR"/mise/config.toml
    "$ZSH_CONF_DIR"/Brewfile "$ZSH_CONF_DIR"/install.sh
    "$ZSH_CONF_DIR"/README.md "$ZSH_CONF_DIR"/CLAUDE.md
    "$ZSH_CONF_DIR"/local.zsh "$ZSH_CONF_DIR"/.editorconfig "$ZSH_CONF_DIR"/.gitignore
    "$XDG_CONFIG_HOME"/television/config.toml
    "$XDG_CONFIG_HOME"/ghostty/config.ghostty
    "$XDG_CONFIG_HOME"/yazi/yazi.toml "$XDG_CONFIG_HOME"/yazi/keymap.toml "$XDG_CONFIG_HOME"/yazi/init.lua
    "$XDG_CONFIG_HOME"/lazygit/config.yml
    "$XDG_CONFIG_HOME"/ov/config.yaml
    "$XDG_CONFIG_HOME"/nvim/init.lua "$XDG_CONFIG_HOME"/nvim/stylua.toml
    "$XDG_CONFIG_HOME"/zsh-secrets/secrets.zsh "$HOME"/.gitconfig
    "${CONF_EXTRA_FILES[@]}"
  )
  reply=()
  for f in "${files[@]}"; do
    [[ -f "$f" ]] && reply+=("${f:A}")
  done
  reply=("${(@u)reply}")
}

# 敏感文件禁预览 glob 规则写入 $reply：默认覆盖密钥/凭据路径，local.zsh 可用 CONF_NO_PREVIEW 追加。
_conf_no_preview_patterns() {
  emulate -L zsh
  local pat
  local -a patterns=(
    '*/zsh-secrets/*'
    '*/.ssh/*'
    '*/.gnupg/*'
    '*/.netrc'
    '*/.git-credentials'
    '*/.aws/credentials'
    '*/.kube/config'
    '*/.config/gh/hosts.yml'
    '*/.docker/config.json'
    '*/.npmrc'
    '*/.pypirc'
    '*/.env'
    '*/.env.*'
    '*/credentials/*'
    '*/secrets/*'
    '*/secrets.*'
    "${CONF_NO_PREVIEW[@]}"
  )
  reply=()
  for pat in "${patterns[@]}"; do
    [[ -n "$pat" ]] && reply+=("$pat")
  done
}

# 构造 conf 的 fzf 占位符命令到 $REPLY：zsh -c <守卫脚本> _ <mode> {} <转义后的禁预览模式...>。
# 守卫脚本把模式作为位置参数逐个匹配：命中敏感路径即禁用操作（preview 模式打印提示后退出），
# 否则按 mode 执行 bat 预览（preview）或系统默认程序打开（open）；{} 由 fzf 替换为当前候选路径。
_conf_fzf_cmd() {
  emulate -L zsh
  local mode="$1"
  shift
  local script='
mode="$1"
file="$2"
shift 2
for pat in "$@"; do
  if [[ -n "$pat" && "$file" == ${~pat} ]]; then
    [[ "$mode" == preview ]] && print -r -- "[敏感文件，已禁用预览]"
    exit 0
  fi
done
if [[ "$mode" == open ]]; then
  open "$file"
else
  bat --color=always --style=plain --paging=never -- "$file"
fi
'
  local p
  local -a quoted=()
  for p in "$@"; do
    quoted+=("${(q)p}")
  done
  REPLY="zsh -c ${(q)script} _ $mode {}"
  (( ${#quoted[@]} )) && REPLY+=" ${(j: :)quoted}"
}

# 按真实路径去重后交给 fzf 预览并打开，可选传初始查询（多词空格 AND，如 conf zsh lib）。
# 密钥与常见凭据路径默认禁用预览与 Ctrl+O 系统打开；任意文件走 vf / Ctrl+X Ctrl+F，目录走 z / Alt+C / y。
conf() {
  emulate -L zsh
  _conf_candidate_files
  local -a picked=("${reply[@]}")
  (( ${#picked[@]} )) || { print -u2 -- 'conf：清单中没有可用文件'; return 1 }

  _conf_no_preview_patterns
  local -a no_preview=("${reply[@]}")
  _conf_fzf_cmd preview "${no_preview[@]}"
  local preview_cmd="$REPLY"
  _conf_fzf_cmd open "${no_preview[@]}"
  local open_cmd="$REPLY"

  local selected
  selected=$(printf '%s\n' "${picked[@]}" | command fzf --height 60% --reverse \
    --query "$*" \
    --bind 'ctrl-y:execute-silent(pbcopy < {})+abort' \
    --bind "ctrl-o:execute-silent(${open_cmd})" \
    --preview "$preview_cmd") || return
  [[ -n "$selected" ]] && "${EDITOR:-nvim}" "$selected"
}

# ── Git ──

# ginit 步骤 1：校验当前目录可作为新仓库根（不在子目录、尚无提交）；非仓库则初始化。
_ginit_prepare_repo() {
  emulate -L zsh
  local top
  if command git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    top=$(command git rev-parse --show-toplevel) || return
    if [[ "$top" != "${PWD:A}" ]]; then
      print -u2 -- "当前目录不是仓库根目录（仓库根：$top），中止"
      return 1
    fi
    if command git rev-parse --verify -q HEAD >/dev/null; then
      print -u2 -- '仓库已有提交，中止'
      return 1
    fi
  else
    command git init || return
  fi
}

# ginit 步骤 2：缺失 .gitignore 时从模板生成。
_ginit_ensure_gitignore() {
  emulate -L zsh
  [[ ! -e .gitignore && ! -L .gitignore ]] || return 0
  local template="${ZSH_CONF_DIR:-${ZDOTDIR:-$HOME/.config/zsh}}/gitignore.template"
  [[ -f "$template" ]] || { print -u2 -- "缺少模板：$template"; return 1 }
  command cp -- "$template" .gitignore || return
  print -r -- '已创建 .gitignore'
}

# 暂存区安全护栏：超过 200 文件或含 >50MB 大文件时要求确认；非交互拒绝。
# $1 为操作描述（如「自动提交」「提交并推送」「修正并强推」），供所有 Git 提交入口复用。
_git_confirm_staged_safety() {
  emulate -L zsh
  local action="$1"
  # 用 -z 按 NUL 切分，兼容含空格/换行的文件名（按行切分会把单个路径拆碎，导致大小检查失效）。
  local -a staged fst
  staged=( ${(0)"$(command git diff --cached --name-only -z)"} )
  staged=( ${staged:#} )
  local max_files=200 max_bytes=$(( 50 * 1024 * 1024 ))
  local big_found=0 f
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    for f in "${staged[@]}"; do
      [[ -f "$f" ]] || continue
      zstat -A fst +size -- "$f" 2>/dev/null && (( fst[1] > max_bytes )) && { big_found=1; break }
    done
  fi
  (( ${#staged} > max_files || big_found )) || return 0
  # 注意用字符串而非 ${big_found:+...}：0 是非空字符串，:+ 会恒展开导致误报。
  local big_note=''
  (( big_found )) && big_note='（含 >50MB 大文件）'
  if [[ ! -t 0 || ! -t 1 ]]; then
    print -u2 -- "已暂存 ${#staged} 个文件${big_note}，非交互环境拒绝${action}（文件保留在暂存区）"
    return 1
  fi
  _zsh_confirm "已暂存 ${#staged} 个文件${big_note}，确认${action}？[y/N] " || {
    print -r -- "已取消${action}（文件保留在暂存区）"
    return 1
  }
}

# 初始化新仓库：校验/初始化 → 补齐 .gitignore → 暂存 → 兜底确认 → 初始提交。
ginit() {
  emulate -L zsh
  (( $# == 0 )) || { print -u2 -- '用法：ginit'; return 2 }
  _ginit_prepare_repo || return
  _ginit_ensure_gitignore || return
  command git add -A || return
  _git_confirm_staged_safety '自动提交' || return
  command git commit -m '初始提交'
}

# 新建并推送分支。
gnew() {
  emulate -L zsh
  (( $# == 1 )) || { print -u2 -- '用法：gnew <分支名>'; return 2 }
  command git checkout -b "$1" && command git push -u origin "$1"
}

# 删除已合并的本地分支（默认以 main 为基准、无 main 退回 master/HEAD；保留基准分支、main/master/develop 与当前分支）。
# 可传一个分支名作合并基准：gprune-local [基准分支]。
gprune-local() {
  emulate -L zsh
  (( $# <= 1 )) || { print -u2 -- '用法：gprune-local [基准分支]'; return 2 }
  local base="${1:-}" current branch cand rc=0
  if [[ -z "$base" ]]; then
    for cand in main master; do
      if command git show-ref --verify -q "refs/heads/$cand"; then
        base="$cand"
        break
      fi
    done
    [[ -n "$base" ]] || base=HEAD
  fi
  command git rev-parse --verify -q "$base" >/dev/null || { print -u2 -- "无效基准分支：$base"; return 1 }
  current=$(command git rev-parse --abbrev-ref HEAD) || return
  for branch in ${(f)"$(command git for-each-ref "--merged=$base" --format='%(refname:short)' refs/heads)"}; do
    (( $#branch )) || continue
    [[ $branch == "$base" || $branch == "$current" || $branch == main || $branch == master || $branch == develop ]] && continue
    command git branch -d -- "$branch" || rc=1
  done
  return $rc
}

# 暂存全部改动、提交并推送；未提供提交信息时需交互确认（非交互拒绝）。
gacp() {
  emulate -L zsh
  (( $# <= 1 )) || { print -u2 -- '用法：gacp [提交信息]'; return 2 }
  local msg="${1:-更新}"
  command git add -A || return
  command git diff --cached --stat
  _git_confirm_staged_safety '提交并推送' || return
  if (( $# == 0 )); then
    _zsh_confirm "未提供提交信息，将使用“${msg}”提交并推送，继续？[y/N] " || {
      print -r -- '已取消提交（改动保留在暂存区）'
      return 1
    }
  fi
  command git commit -m "$msg" && command git push
}

# 修正上次提交并强推；拒绝在 main/master 上改写历史。
gfix() {
  emulate -L zsh
  (( $# == 0 )) || { print -u2 -- '用法：gfix'; return 2 }
  local branch
  branch=$(command git rev-parse --abbrev-ref HEAD 2>/dev/null) || return
  if [[ "$branch" == main || "$branch" == master ]]; then
    print -u2 -- "拒绝在 $branch 上 amend 并强推；请切换分支或手动处理"
    return 1
  fi
  command git add -A || return
  command git diff --cached --stat
  _git_confirm_staged_safety '修正并强推' || return
  command git commit --amend --no-edit && command git push --force-with-lease
}

# ── 危险 Git 操作：保留短命令，但一律交互确认；非交互拒绝 ──

gclean() {
  emulate -L zsh
  _zsh_run_confirmed '确认执行 git clean -fd（删除未跟踪文件/目录）？[y/N] ' git clean -fd
}

grh() {
  emulate -L zsh
  _zsh_run_confirmed '确认执行 git reset --hard（丢弃暂存与未提交改动）？[y/N] ' git reset --hard
}

gbrD() {
  emulate -L zsh
  _zsh_run_confirmed '确认强制删除本地分支？[y/N] ' git branch --delete --force "$@"
}

gpsf() {
  emulate -L zsh
  _zsh_run_confirmed '确认使用 force-with-lease 强推当前分支？[y/N] ' git push --force-with-lease "$@"
}

gca() {
  emulate -L zsh
  _zsh_run_confirmed '确认修正上次提交（不编辑信息）？[y/N] ' git commit -v --amend --no-edit
}

gcam() {
  emulate -L zsh
  _zsh_run_confirmed '确认暂存全部并修正上次提交（不编辑信息）？[y/N] ' git commit --all --amend --no-edit
}

gplr() {
  emulate -L zsh
  _zsh_run_confirmed '确认执行 git pull --rebase --autostash（改写本地历史）？[y/N] ' git pull --rebase --autostash "$@"
}

dprune() {
  emulate -L zsh
  _zsh_run_confirmed '确认执行 docker system prune -af --volumes（删除容器/镜像/卷/网络）？[y/N] ' docker system prune -af --volumes
}

# ── 文件 ──

# 用 Television 选文件并用 $EDITOR（默认 nvim）打开。
vf() {
  emulate -L zsh
  local file
  file=$(_zsh_tv_pick_file) || return
  [[ -n "$file" ]] && "${EDITOR:-nvim}" "$file"
}

# 创建带时间戳的备份，重名时追加序号。
bak() {
  emulate -L zsh
  (( $# == 1 )) || { print -u2 -- '用法：bak <文件>'; return 2 }
  [[ -f $1 ]] || { print -u2 -- "不是文件：$1"; return 1 }
  local base="$1.$(command date +%Y%m%d_%H%M%S)"
  local dst="$base.bak"
  local i=1
  while [[ -e $dst ]]; do
    dst="$base.$i.bak"
    (( i++ ))
  done
  command cp -- "$1" "$dst" || return
  print -r -- "$dst"
}

# 用 jaq（已安装时，启动更快）或 python3 -m json.tool 格式化文件参数或 stdin，并交给 bat 做 JSON 高亮。
# 做成函数而非缩写：管道缩写展开后接文件名会把文件名拼到 bat 而不是格式化器上。
jsonl() {
  emulate -L zsh
  setopt PIPE_FAIL
  # 无参数且 stdin 是 TTY 时 jaq/json.tool 会挂住等待键入，此时直接报用法退出。
  if (( $# > 1 )) || { (( $# == 0 )) && [[ -t 0 ]]; }; then
    print -u2 -- '用法：jsonl [文件]（无参数时从管道读入）'
    return 2
  fi
  if (( $+commands[jaq] )); then
    command jaq . "$@" | command bat -l json --paging=never --style=plain
  else
    command python3 -m json.tool "$@" | command bat -l json --paging=never --style=plain
  fi
}

# 按扩展名解压；任一文件失败/不支持都会记入 rc 并在结束时返回非零。
# 安全提示：仅解压可信归档；tar/unzip 等不会阻止归档内的路径穿越。
# tar 各格式统一用 `tar xf` 由 bsdtar/libarchive 自动识别压缩算法（无需 z/j/J）。
# 注：不含 .zst——本机未安装 zstd（Brewfile 未声明），如未来需要 zst 先安装 zstd 再补测试。
extract() {
  emulate -L zsh
  (( $# )) || { print -u2 -- '用法：extract <文件>...'; return 2 }
  local f arg
  local rc=0
  for f in "$@"; do
    if [[ ! -f $f ]]; then
      print -u2 -- "不是文件：$f"
      rc=1
      continue
    fi
    # 以 - 开头的文件名加 ./ 前缀，避免被各解压工具当作选项（不依赖各工具对 -- 的支持差异）。
    arg="$f"
    [[ $arg == -* ]] && arg="./$arg"
    case $f in
      *.tar.gz | *.tgz | *.tar.bz2 | *.tbz2 | *.tar.xz | *.txz | *.tar)
        command tar xf "$arg" || rc=1 ;;
      *.bz2)       command bunzip2 "$arg" || rc=1 ;;
      *.rar)       command 7z x "$arg" || rc=1 ;;
      *.gz)        command gunzip "$arg" || rc=1 ;;
      *.zip)       command unzip "$arg" || rc=1 ;;
      *.Z)         command uncompress "$arg" || rc=1 ;;
      *.7z)        command 7z x "$arg" || rc=1 ;;
      *)           print -u2 -- "无法识别的格式：$f"; rc=1 ;;
    esac
  done
  return $rc
}

# 压缩为 tar.gz。
compress() {
  emulate -L zsh
  (( $# >= 2 )) || { print -u2 -- '用法：compress <目标.tar.gz> <源文件/目录>...'; return 2 }
  local dest="$1"; shift
  command tar czf "$dest" -- "$@"
}

# ── 进程 ──

# 内部：结束指定 PID 列表；首参为信号（-TERM / -KILL），其余为 PID。
# TTY 下交互确认；非交互拒绝（与 ginit/gacp 同策略），环境变量 ZSH_KILL_YES=1 显式跳过（psk / pk 共用）。
# 返回 1 仅表示未确认取消；kill 本身不透传退出码——个别 PID 在列出后恰好退出属正常竞态，
# 真实结束与否由 pk 的存活轮询给出权威判定。
_zsh_kill_pids() {
  emulate -L zsh
  local sig="$1"
  shift
  local -a pids=("$@")
  command ps -p "${(j:,:)pids}" -o pid=,command= 2>/dev/null
  if [[ -z "${ZSH_KILL_YES:-}" ]]; then
    _zsh_confirm '确认结束以上进程？[y/N] ' || {
      print -u2 -- '未确认（非交互环境需显式设置 ZSH_KILL_YES=1），已取消'
      return 1
    }
  fi
  command kill "$sig" -- "${pids[@]}" 2>/dev/null
  return 0
}

# 筛选仍在运行的 PID 写入 $reply：ps STAT 以 Z 开头表示已终止待回收的僵尸进程，不算存活。
# ps 本身失败（权限受限/环境异常）且无输出时回退 kill -0，避免空结果被调用方误判为「全部已退出」。
_zsh_running_pids() {
  emulate -L zsh
  reply=()
  (( $# )) || return 0
  local -a pids=("$@")
  local line out rc=0
  local -a fields
  out=$(command ps -p "${(j:,:)pids}" -o pid=,stat= 2>/dev/null) || rc=$?
  if [[ -z "$out" && $rc -ne 0 ]]; then
    local p
    for p in "${pids[@]}"; do
      command kill -0 "$p" 2>/dev/null && reply+=("$p")
    done
    return 0
  fi
  for line in "${(@f)out}"; do
    fields=( ${=line} )
    (( ${#fields[@]} >= 2 )) || continue
    [[ "${fields[2]}" != Z* ]] && reply+=("${fields[1]}")
  done
}

# 列出监听指定 TCP 端口的 PID 写入 $reply（严格 -sTCP:LISTEN，并剔除当前 shell 与父进程）。
_zsh_listen_pids() {
  emulate -L zsh
  local raw filtered
  raw=$(command lsof -nP -tiTCP:"$1" -sTCP:LISTEN 2>/dev/null)
  filtered=$(_zsh_filter_pids "$raw")
  reply=( ${=filtered} )
}

# 按模式查找 PID 写入 $reply（pgrep -f，并剔除当前 shell 与父进程）。
_zsh_pgrep_pids() {
  emulate -L zsh
  local raw filtered
  raw=$(command pgrep -f -- "$1" 2>/dev/null)
  filtered=$(_zsh_filter_pids "$raw")
  reply=( ${=filtered} )
}

# 轮询等待 PID 全部退出：全部退出返回 0；超时返回 1 并把仍存活的 PID 写入 $reply。
_zsh_wait_pids_exit() {
  emulate -L zsh
  local -i timeout_ms="$1" poll_interval_ms=100 waited_ms=0
  shift
  local -a remaining=("$@")
  while true; do
    _zsh_running_pids "${remaining[@]}"
    remaining=("${reply[@]}")
    (( ${#remaining[@]} )) || { reply=(); return 0 }
    if (( waited_ms >= timeout_ms )); then
      reply=("${remaining[@]}")
      return 1
    fi
    command sleep $(( poll_interval_ms / 1000.0 ))
    (( waited_ms += poll_interval_ms ))
  done
}

# 解析进程结束等待超时（毫秒）到 $REPLY：默认 2000，支持 ZSH_KILL_TIMEOUT_MS；pk 兼容 PK_TIMEOUT_MS。
_zsh_kill_timeout_ms() {
  local raw="${ZSH_KILL_TIMEOUT_MS:-${PK_TIMEOUT_MS:-2000}}"
  [[ "$raw" == <-> ]] || { print -u2 -- "无效等待超时：$raw（应为非负整数毫秒）"; return 2 }
  REPLY="$raw"
}

# 发送信号并等待退出：全部退出返回 0；未确认或超时返回 1，仍存活 PID 写入 $reply。
_zsh_signal_and_wait() {
  emulate -L zsh
  local sig="$1" timeout_ms="$2"
  shift 2
  _zsh_kill_pids "$sig" "$@" || return 1
  _zsh_wait_pids_exit "$timeout_ms" "$@"
}

# 按模式结束进程；TTY 下确认，非交互拒绝（ZSH_KILL_YES=1 显式跳过），发送后轮询确认退出。
psk() {
  emulate -L zsh
  local pattern="${1:-}"
  [[ -n "$pattern" ]] || { print -u2 -- '用法：psk <名称或模式>'; return 2 }
  _zsh_kill_timeout_ms || return
  local -i timeout_ms=$REPLY
  _zsh_pgrep_pids "$pattern"
  local -a pids=("${reply[@]}")
  if (( ! $#pids )); then
    print -u2 -- "没有进程匹配：$pattern"
    return 1
  fi
  # 发送前二次查询，缩小 PID 复用/进程退出造成的误杀窗口；集合变化则取消。
  local pids_before="${(j:,:)${(o)pids}}"
  _zsh_pgrep_pids "$pattern"
  local pids_after="${(j:,:)${(o)reply}}"
  [[ "$pids_before" == "$pids_after" ]] || { print -u2 -- '匹配进程已变化，已取消；请重试'; return 1 }
  print -r -- "将要结束：${(j:,:)pids}"
  _zsh_signal_and_wait -TERM "$timeout_ms" "${pids[@]}" || {
    print -u2 -- "psk：信号已发送但进程未在 ${timeout_ms}ms 内退出（PID: ${(j:,:)reply}）"
    return 1
  }
  print -r -- "已结束匹配进程：${(j:,:)pids}"
}

# 结束监听指定 TCP 端口的进程（默认 SIGTERM 优雅退出，传 -9 用 SIGKILL）。
# TTY 下确认，非交互拒绝（ZSH_KILL_YES=1 显式跳过）。
# 严格限定 -sTCP:LISTEN：绝不误杀本机主动外连到该端口的客户端进程。
# 发送信号后轮询确认进程真正退出（默认最多等 2000ms，可用 PK_TIMEOUT_MS 调整）再报“已结束”。
pk() {
  emulate -L zsh
  local sig=-TERM port
  local -i timeout_ms=2000
  if [[ "${1:-}" == -9 || "${1:-}" == --force ]]; then
    sig=-KILL
    shift
  fi
  (( $# == 1 )) || { print -u2 -- '用法：pk [-9] <TCP端口号>'; return 2 }
  port="$1"
  [[ "$port" == <-> && "$port" -ge 1 && "$port" -le 65535 ]] || { print -u2 -- "无效端口：$port"; return 2 }
  _zsh_kill_timeout_ms || return
  local -i timeout_ms=$REPLY

  _zsh_listen_pids "$port"
  local -a pids=("${reply[@]}")
  (( $#pids )) || { print -u2 -- "端口 $port 无 TCP 监听进程"; return 1 }
  # 发送前二次查询，缩小 PID 复用/进程退出造成的误杀窗口；集合变化则取消。
  local pids_before="${(j:,:)${(o)pids}}"
  _zsh_listen_pids "$port"
  local pids_after="${(j:,:)${(o)reply}}"
  [[ "$pids_before" == "$pids_after" ]] || { print -u2 -- "端口 $port 的监听进程已变化，已取消；请重试"; return 1 }
  print -r -- "端口 $port 监听进程：${(j:,:)pids}"
  # 返回 1 只可能是未确认取消；kill 的竞态失败不早退，交给存活轮询判定真实结果。
  _zsh_signal_and_wait "$sig" "$timeout_ms" "${pids[@]}" || {
    print -u2 -- "pk：信号已发送但进程未在 ${timeout_ms}ms 内退出（PID: ${(j:,:)reply}），可加 -9 强制结束"
    return 1
  }
  print -r -- "已结束端口 $port 上的监听进程"
}

# ── 系统信息 ──

# 显示空闲内存（free + inactive + speculative）。
meminfo() {
  emulate -L zsh
  command vm_stat | command perl -ne '
    if (/page size of (\d+)/) { $size = $1 }
    if (/Pages (?:free|inactive|speculative):\s+(\d+)/) { $free += $1 }
    END { printf "空闲: %.1f GB\n", $free*$size/1024/1024/1024 }
  '
}

# 显示根分区使用量。
diskinfo() {
  emulate -L zsh
  command df -h / | command tail -1 | command awk '{print "使用: " $3 "/" $2 " (" $5 ")"}'
}

# ── 更新 ──

# 在 up 的局部作用域内执行一步更新：失败只记录不中断（zsh 动态作用域可见 failed）。
_zsh_update_step() {
  local label="$1"
  shift
  command "$@" || failed+=("$label")
}

# 更新 Homebrew、mise、uv、tldr；zinit 与全部插件均已锁定，不在此自动更新。
# up [--verify]：更新成功后可选运行完整 lint + smoke；单步失败不中断，结束时汇总。
up() {
  emulate -L zsh
  if (( $# > 1 )) || { (( $# == 1 )) && [[ "$1" != --verify ]]; }; then
    print -u2 -- '用法：up [--verify]'
    return 2
  fi
  local verify=0
  (( $# == 1 )) && verify=1
  local -a failed=()
  if (( $+commands[brew] )); then
    _zsh_update_step 'brew update' brew update
    _zsh_update_step 'brew upgrade' brew upgrade --greedy-auto-updates
    _zsh_update_step 'brew cleanup' brew cleanup
  fi
  if (( $+commands[mise] )); then
    _zsh_update_step 'mise upgrade' mise upgrade --bump
    _zsh_update_step 'mise prune' mise prune
  fi
  if (( $+commands[uv] )); then
    _zsh_update_step 'uv python upgrade' uv python upgrade
    _zsh_update_step 'uv tool upgrade' uv tool upgrade --all
  fi
  if (( $+commands[tldr] )); then
    _zsh_update_step 'tldr update' tldr --update
  fi
  if (( ${#failed} )); then
    print -u2 -r -- "部分更新步骤失败：${(j:, :)failed}"
    return 1
  fi
  if (( verify )); then
    [[ -n ${ZSH_CONF_DIR:-} ]] || { print -u2 -- '缺少 ZSH_CONF_DIR，无法运行验证'; return 1 }
    (cd "$ZSH_CONF_DIR" && mise run lint && mise run test)
  fi
}

# 查询软件的 Bundle ID
bid() {
  emulate -L zsh
  if (( $# != 1 )); then
    print -u2 -- '用法: bid <应用名>  例如: bid vscode'
    return 2
  fi
  # App 名做引号转义后再拼入 AppleScript，避免名称里的引号破坏语句。
  local esc=${1//\\/\\\\}
  esc=${esc//\"/\\\"}
  local id
  id=$(osascript -e "id of app \"$esc\"" 2>/dev/null) || {
    print -u2 -- "未找到应用: $1"
    return 1
  }
  print -r -- "$id"
}
