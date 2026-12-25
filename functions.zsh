# ~/.config/zsh/functions.zsh —— 个人函数集合。
# 函数统一用 emulate -L zsh 隔离用户选项（KSH_ARRAYS 等）。

# ── 内部 helper ──

# TTY 交互确认：返回 0 表示确认；非 TTY 默认返回 0，第二参传 fail 时返回 1。
_zsh_confirm() {
  emulate -L zsh
  local prompt="$1" non_tty="${2:-}" ans
  if [[ ! -t 0 || ! -t 1 ]]; then
    [[ "$non_tty" == fail ]] && return 1
    return 0
  fi
  print -rn -- "$prompt" >/dev/tty 2>/dev/null || return 1
  read -r ans </dev/tty || return 1
  ans=${ans//$'\r'/}
  [[ "$ans" == [yY] || "$ans" == [yY][eE][sS] ]]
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
  local tmp cwd dir rc
  tmp=$(command mktemp "${TMPDIR:-/tmp}/yazi-cwd.XXXXXX") || return 1
  if (( $# == 0 )); then
    command yazi --cwd-file="$tmp"
  elif [[ -d "$1" ]]; then
    command yazi "$1" --cwd-file="$tmp"
  else
    dir=$(command zoxide query -- "$1") || { command rm -f -- "$tmp"; return 1 }
    command yazi "$dir" --cwd-file="$tmp"
  fi
  rc=$?
  cwd=
  IFS= read -r cwd < "$tmp" || true
  command rm -f -- "$tmp"
  (( rc == 0 )) || return $rc
  if [[ -n "$cwd" && "$cwd" != "$PWD" && -d "$cwd" ]]; then
    builtin cd -- "$cwd"
  fi
}

# ── Git ──

# 初始化新仓库：缺失 .gitignore 时从模板生成，并创建初始提交。
ginit() {
  emulate -L zsh
  (( $# == 0 )) || { print -u2 -- '用法：ginit'; return 2 }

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

  if [[ ! -e .gitignore && ! -L .gitignore ]]; then
    local template="${ZSH_CONF_DIR:-${ZDOTDIR:-$HOME/.config/zsh}}/gitignore.template"
    [[ -f "$template" ]] || { print -u2 -- "缺少模板：$template"; return 1 }
    command cp -- "$template" .gitignore || return
    print -r -- '已创建 .gitignore'
  fi
  command git add -A || return

  # 大量文件或超大文件（>50MB）兜底确认，避免一键把大产物/密钥打包进初始提交。
  # 用 -z 按 NUL 切分，兼容含空格/换行的文件名（按行切分会把单个路径拆碎，导致大小检查失效）。
  local -a staged fst
  staged=( ${(0)"$(command git diff --cached --name-only -z)"} )
  staged=( ${staged:#} )
  local big_found=0 f
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    for f in "${staged[@]}"; do
      [[ -f "$f" ]] || continue
      zstat -A fst +size -- "$f" 2>/dev/null && (( fst[1] > 52428800 )) && { big_found=1; break }
    done
  fi
  if (( ${#staged} > 200 || big_found )); then
    # 注意用字符串而非 ${big_found:+...}：0 是非空字符串，:+ 会恒展开导致误报。
    local big_note=''
    (( big_found )) && big_note='（含 >50MB 大文件）'
    if [[ -t 0 && -t 1 ]]; then
      _zsh_confirm "已暂存 ${#staged} 个文件${big_note}，确认提交初始 commit？[y/N] " || {
        print -r -- '已取消提交（文件保留在暂存区）'
        return 1
      }
    else
      print -u2 -- "已暂存 ${#staged} 个文件${big_note}，非交互环境拒绝自动提交（文件保留在暂存区）"
      return 1
    fi
  fi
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
  if (( $# == 0 )); then
    _zsh_confirm "未提供提交信息，将使用“${msg}”提交并推送，继续？[y/N] " fail || {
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
  command git add -A && command git commit --amend --no-edit && command git push --force-with-lease
}

# ── 文件 ──

# 用 Television 选文件并用 Neovim 打开。
vf() {
  emulate -L zsh
  local file
  file=$(_zsh_tv_pick_file) || return
  [[ -n "$file" ]] && command nvim "$file"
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
  (( $# <= 1 )) || { print -u2 -- '用法：jsonl [文件]'; return 2 }
  if (( $+commands[jaq] )); then
    command jaq . "$@" | command bat -l json --paging=never --style=plain
  else
    command python3 -m json.tool "$@" | command bat -l json --paging=never --style=plain
  fi
}

# 按扩展名解压；任一文件失败/不支持都会记入 rc 并在结束时返回非零。
# tar 各格式统一用 `tar xf` 由 bsdtar/libarchive 自动识别压缩算法（无需 z/j/J）。
# 注：不含 .zst——本机未安装 zstd（Brewfile 未声明），如未来需要 zst 先安装 zstd 再补测试。
extract() {
  emulate -L zsh
  (( $# )) || { print -u2 -- '用法：extract <文件>...'; return 2 }
  local f
  local rc=0
  for f in "$@"; do
    if [[ ! -f $f ]]; then
      print -u2 -- "不是文件：$f"
      rc=1
      continue
    fi
    case $f in
      *.tar.gz | *.tgz | *.tar.bz2 | *.tbz2 | *.tar.xz | *.txz | *.tar)
        command tar xf "$f" || rc=1 ;;
      *.bz2)       command bunzip2 "$f" || rc=1 ;;
      *.rar)       command 7z x "$f" || rc=1 ;;
      *.gz)        command gunzip "$f" || rc=1 ;;
      *.zip)       command unzip "$f" || rc=1 ;;
      *.Z)         command uncompress "$f" || rc=1 ;;
      *.7z)        command 7z x "$f" || rc=1 ;;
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
# TTY 下交互确认，PSK_YES=1（或 PK_YES=1）跳过确认。
_zsh_kill_pids() {
  emulate -L zsh
  local sig="$1"
  shift
  local -a pids=("$@")
  command ps -p "${(j:,:)pids}" -o pid=,command= 2>/dev/null
  if [[ -z "${PSK_YES:-}" && -z "${PK_YES:-}" ]]; then
    _zsh_confirm '确认结束以上进程？[y/N] ' || { print -r -- '已取消'; return 1; }
  fi
  command kill "$sig" -- "${pids[@]}"
}

# 按模式结束进程；TTY 下确认，PSK_YES=1 跳过。
psk() {
  emulate -L zsh
  local pattern="${1:-}"
  [[ -n "$pattern" ]] || { print -u2 -- '用法：psk <名称或模式>'; return 2 }
  local raw filtered
  raw=$(command pgrep -f -- "$pattern" 2>/dev/null)
  filtered=$(_zsh_filter_pids "$raw")
  local -a pids=( ${=filtered} )
  if (( ! $#pids )); then
    print -u2 -- "没有进程匹配：$pattern"
    return 1
  fi
  print -r -- "将要结束：${(j:,:)pids}"
  _zsh_kill_pids -TERM "${pids[@]}"
}

# 结束监听指定 TCP 端口的进程（默认 SIGTERM 优雅退出，传 -9 用 SIGKILL）。
# 严格限定 -sTCP:LISTEN：绝不误杀本机主动外连到该端口的客户端进程。
pk() {
  emulate -L zsh
  local sig=-TERM port
  if [[ "${1:-}" == -9 || "${1:-}" == --force ]]; then
    sig=-KILL
    shift
  fi
  (( $# == 1 )) || { print -u2 -- '用法：pk [-9] <TCP端口号>'; return 2 }
  port="$1"
  [[ "$port" == <-> && "$port" -ge 1 && "$port" -le 65535 ]] || { print -u2 -- "无效端口：$port"; return 2 }
  local raw filtered
  raw=$(command lsof -nP -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)
  filtered=$(_zsh_filter_pids "$raw")
  local -a pids=( ${=filtered} )
  (( $#pids )) || { print -u2 -- "端口 $port 无 TCP 监听进程"; return 1 }
  print -r -- "端口 $port 监听进程：${(j:,:)pids}"
  _zsh_kill_pids "$sig" "${pids[@]}" && print -r -- "已结束端口 $port 上的监听进程"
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

# 更新 Homebrew、mise、uv、zinit 未锁定插件、tldr；单步失败不中断，结束时汇总失败步骤。
# 注：1) zinit 本体版本由 install.sh 的 ZINIT_VERSION 锁定，不在这里 self-update；
#     2) zsh-abbr 与 YSU 由 ver pin 锁定，up 只更新未 pin 的视觉类插件，避免对 pin SHA 执行 git pull；
#     3) 不自动运行 smoke：更新与验证解耦，验证用 `mise run test` 单独跑。
up() {
  emulate -L zsh
  local -a failed=()
  if (( $+commands[brew] )); then
    command brew update || failed+=('brew update')
    command brew upgrade --greedy-auto-updates || failed+=('brew upgrade')
    command brew cleanup || failed+=('brew cleanup')
  fi
  if (( $+commands[mise] )); then
    command mise upgrade || failed+=('mise upgrade')
    command mise prune || failed+=('mise prune')
  fi
  if (( $+commands[uv] )); then
    command uv tool upgrade --all || failed+=('uv tool upgrade')
  fi
  if (( $+functions[zinit] )); then
    zinit update --parallel --no-pager Aloxaf/fzf-tab zsh-users/zsh-autosuggestions zdharma-continuum/fast-syntax-highlighting || failed+=('zinit plugins')
  fi
  if (( $+commands[tldr] )); then
    command tldr --update || failed+=('tldr update')
  fi
  if (( ${#failed} )); then
    print -u2 -r -- "部分更新步骤失败：${(j:, :)failed}"
    return 1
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
