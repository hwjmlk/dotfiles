# ~/.config/zsh/functions.zsh —— 个人函数集合。
# 函数统一用 emulate -L zsh 隔离用户选项（KSH_ARRAYS 等）。

# ── 目录 ──

# 创建目录并进入最后一级。
take() {
  emulate -L zsh
  (( $# )) || { print -u2 -- '用法：take <目录>...'; return 2 }
  command mkdir -p -- "$@" && cd -- "${@:$#}"
}

# yazi；无参直接打开，目录直接打开，否则走 zoxide 查询。
y() {
  emulate -L zsh
  (( $# <= 1 )) || { print -u2 -- '用法：y [目录或 zoxide 查询]'; return 2 }
  (( $+commands[yazi] )) || { print -u2 -- '未安装 yazi'; return 1 }
  if (( $# == 0 )); then
    command yazi
  elif [[ -d "$1" ]]; then
    command yazi "$1"
  else
    (( $+commands[zoxide] )) || { print -u2 -- '未安装 zoxide，无法按名称查询目录'; return 1 }
    local dir
    dir=$(command zoxide query -- "$1") || return
    command yazi "$dir"
  fi
}

# ── Git ──

# 初始化新仓库：缺失 .gitignore 时从模板生成，并创建初始提交。
ginit() {
  emulate -L zsh
  (( $# == 0 )) || { print -u2 -- '用法：ginit'; return 2 }

  # 防止在已有仓库的子目录中误提交父仓库。
  local top
  if command git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    top=$(command git rev-parse --show-toplevel) || return
    if [[ "$top" != "${PWD:A}" ]]; then
      print -u2 -- "当前目录不是仓库根目录（仓库根：$top），中止"
      return 1
    fi
  else
    command git init || return
  fi

  if [[ ! -e .gitignore && ! -L .gitignore ]]; then
    local template="${ZDOTDIR:-$HOME/.config/zsh}/gitignore.template"
    [[ -f "$template" ]] || { print -u2 -- "缺少模板：$template"; return 1 }
    command cp -- "$template" .gitignore || return
    print -r -- '已创建 .gitignore'
  fi
  command git add -A || return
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
  (( $+commands[tv] )) || { print -u2 -- '未安装 tv'; return 1 }
  (( $+commands[nvim] )) || { print -u2 -- '未安装 nvim'; return 1 }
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

# 按模式结束进程；TTY 下确认，PSK_YES=1 跳过。
psk() {
  emulate -L zsh
  local pattern="${1:-}" pids ans
  [[ -n "$pattern" ]] || { print -u2 -- '用法：psk <名称或模式>'; return 2 }
  pids=( ${(f)"$(command pgrep -f -- "$pattern" 2>/dev/null)"} )
  pids=( ${(@)pids:#} )
  pids=( ${(@)pids:#$$} )
  pids=( ${(@)pids:#$PPID} )
  if (( ! $#pids )); then
    print -u2 -- "没有进程匹配：$pattern"
    return 1
  fi
  print -r -- "将要结束：${(j:,:)pids}"
  command ps -p "${(j:,:)pids}" -o pid=,command= 2>/dev/null
  if [[ -t 0 && -t 1 && -z "${PSK_YES:-}" ]]; then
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
  command kill -- "${pids[@]}"
}

# 结束占用指定端口的进程。
pk() {
  emulate -L zsh
  (( $# == 1 )) || { print -u2 -- '用法：pk <端口号>'; return 2 }
  local -a pids
  pids=( ${(f)"$(command lsof -ti:"$1" 2>/dev/null)"} )
  (( $#pids )) || { print -u2 -- "端口 $1 未被占用"; return 1 }
  command kill -9 -- "${pids[@]}" && print -r -- "已杀掉端口 $1 上的进程 ${(j:, :)pids}"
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

# 更新 Homebrew、mise、uv、zinit、tldr；单步失败不中断。
up() {
  emulate -L zsh
  local rc=0
  command brew update || rc=1
  command brew upgrade --greedy-auto-updates || rc=1
  command brew cleanup || rc=1
  command mise upgrade || rc=1
  command mise prune || rc=1
  command uv tool upgrade --all || rc=1
  zinit self-update || rc=1
  zinit update --parallel || rc=1
  command tldr --update || rc=1
  (( rc == 0 )) || print -u2 -- '部分更新步骤失败，请查看上方输出'
  return $rc
}
