# ~/.config/zsh/functions.zsh —— 个人函数集合。
# 函数统一用 emulate -L zsh 隔离用户选项（KSH_ARRAYS 等）。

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
  IFS= read -r cwd < "$tmp"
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
  local -a staged fst
  staged=( ${(f)"$(command git diff --cached --name-only)"} )
  staged=( ${staged:#} )
  local big_found=0 f
  if zmodload -F zsh/stat b:zstat 2>/dev/null; then
    for f in "${staged[@]}"; do
      [[ -f "$f" ]] || continue
      zstat -A fst +size -- "$f" 2>/dev/null && (( fst[1] > 52428800 )) && { big_found=1; break }
    done
  fi
  if (( ${#staged} > 200 || big_found )); then
    if [[ -t 0 && -t 1 ]]; then
      local ans
      print -rn -- "已暂存 ${#staged} 个文件${big_found:+（含 >50MB 大文件）}，确认提交初始 commit？[y/N] " >/dev/tty || return 1
      read -r ans </dev/tty || return 1
      ans=${ans//$'\r'/}
      [[ "$ans" == [yY] || "$ans" == [yY][eE][sS] ]] || { print -r -- '已取消提交（文件保留在暂存区）'; return 1 }
    else
      print -u2 -- "已暂存 ${#staged} 个文件${big_found:+（含 >50MB 大文件）}，非交互环境拒绝自动提交（文件保留在暂存区）"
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

# 删除已合并的本地分支（保留 main/master/develop 与当前分支）。
gprune-local() {
  emulate -L zsh
  local current branch rc=0
  current=$(command git rev-parse --abbrev-ref HEAD) || return
  for branch in ${(f)"$(command git for-each-ref --merged=HEAD --format='%(refname:short)' refs/heads)"}; do
    (( $#branch )) || continue
    [[ $branch == "$current" || $branch == main || $branch == master || $branch == develop ]] && continue
    command git branch -d -- "$branch" || rc=1
  done
  return $rc
}

# 暂存全部改动、提交并推送。
gacp() {
  emulate -L zsh
  local msg="${1:-更新}"
  command git add -A && command git commit -m "$msg" && command git push
}

# 修正上次提交并强推。
gfix() {
  emulate -L zsh
  command git add -A && command git commit --amend --no-edit && command git push --force-with-lease
}

# ── 文件 ──

# 用 Television 选文件并用 Neovim 打开。
vf() {
  emulate -L zsh
  local file
  file=$(command tv files) || return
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

# 按扩展名解压。
extract() {
  emulate -L zsh
  (( $# )) || { print -u2 -- '用法：extract <文件>...'; return 2 }
  local f
  for f in "$@"; do
    [[ -f $f ]] || { print -u2 -- "不是文件：$f"; continue }
    case $f in
      *.tar.bz2)   command tar xjf "$f" ;;
      *.tar.gz)    command tar xzf "$f" ;;
      *.bz2)       command bunzip2 "$f" ;;
      *.rar)       command 7z x "$f" ;;
      *.gz)        command gunzip "$f" ;;
      *.tar)       command tar xf "$f" ;;
      *.tbz2)      command tar xjf "$f" ;;
      *.tgz)       command tar xzf "$f" ;;
      *.zip)       command unzip "$f" ;;
      *.Z)         command uncompress "$f" ;;
      *.7z)        command 7z x "$f" ;;
      *)           print -u2 -- "无法识别的格式：$f" ;;
    esac
  done
}

# 压缩为 tar.gz。
compress() {
  emulate -L zsh
  (( $# >= 2 )) || { print -u2 -- '用法：compress <目标.tar.gz> <源文件/目录>...'; return 2 }
  local dest="$1"; shift
  command tar czf "$dest" "$@"
}

# ── 进程 ──

# 内部：结束指定 PID 列表；首参为信号（-TERM / -KILL），其余为 PID。
# TTY 下交互确认，PSK_YES=1（或 PK_YES=1）跳过确认。
_zsh_kill_pids() {
  emulate -L zsh
  local sig="$1" ans
  shift
  local -a pids=("$@")
  command ps -p "${(j:,:)pids}" -o pid=,command= 2>/dev/null
  if [[ -t 0 && -t 1 && -z "${PSK_YES:-}" && -z "${PK_YES:-}" ]]; then
    print -rn -- '确认结束以上进程？[y/N] ' >/dev/tty 2>/dev/null || return 1
    if ! read -r ans </dev/tty; then
      print -r -- '已取消'
      return 1
    fi
    ans=${ans//$'\r'/}
    if [[ "$ans" != [yY] && "$ans" != [yY][eE][sS] ]]; then
      print -r -- '已取消'
      return 1
    fi
  fi
  command kill "$sig" -- "${pids[@]}"
}

# 按模式结束进程；TTY 下确认，PSK_YES=1 跳过。
psk() {
  emulate -L zsh
  local pattern="${1:-}"
  [[ -n "$pattern" ]] || { print -u2 -- '用法：psk <名称或模式>'; return 2 }
  local -a pids
  pids=( ${(f)"$(command pgrep -f -- "$pattern" 2>/dev/null)"} )
  pids=( ${(@)pids:#} )
  pids=( ${(@)pids:#$$} )
  pids=( ${(@)pids:#$PPID} )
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
  local -a pids
  pids=( ${(f)"$(command lsof -nP -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)"} )
  pids=( ${(@)pids:#} )
  pids=( ${(@)pids:#$$} )
  pids=( ${(@)pids:#$PPID} )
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

# 更新 Homebrew、mise、uv、zinit 插件、tldr；单步失败不中断，结束后跑 smoke 验证配置健康。
# 注：zinit 本体版本由 install.sh 的 ZINIT_VERSION 锁定，不在这里 self-update；zsh-abbr 已由 ver 锁定。
up() {
  emulate -L zsh
  local rc=0
  local repo="${ZSH_CONF_DIR:-${ZDOTDIR:-$HOME/.config/zsh}}"
  command brew update || rc=1
  command brew upgrade --greedy-auto-updates || rc=1
  command brew cleanup || rc=1
  command mise upgrade || rc=1
  command mise prune || rc=1
  command uv tool upgrade --all || rc=1
  zinit update --parallel --no-pager || rc=1
  command tldr --update || rc=1
  if [[ -r "$repo/test/smoke.zsh" ]]; then
    print -r -- '── 更新后配置冒烟验证 ──'
    ZDOTDIR="$repo" zsh "$repo/test/smoke.zsh" || rc=1
  fi
  (( rc == 0 )) || print -u2 -- '部分更新或验证步骤失败，请查看上方输出（仓库可用 git checkout 回退）'
  return $rc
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
