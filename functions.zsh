# ~/.config/zsh/functions.zsh
# 个人函数集合。由 .zshrc 最后加载（优先级最高）。
#
# 归属约定（重构后）：
#   · 能写成「命令 + 参数」并在命令位置输入的  → 一律放 lib/abbr.zsh（abbr）
#   · 含管道/引号/控制流/需要交互确认的        → 一律放这里（函数）
# 本文件不再定义任何 alias —— 与 abbr 同名会造成「交互式走 abbr、脚本走 alias」的语义分叉。

# ── 目录操作 ──

# 创建全部目录并进入最后一级
take() {
  (( $# )) || { print -u2 -- '用法：take <目录>...'; return 2 }
  command mkdir -p -- "$@" && cd -- "${@:$#}"
}

# yazi 文件管理器：无参直接开；给目录直接开；其他参数先走 zoxide 查询
y() {
  (( $# <= 1 )) || { print -u2 -- '用法：y [目录或 zoxide 查询]'; return 2 }
  if (( $# == 0 )); then
    command yazi
  elif [[ -d "$1" ]]; then
    command yazi "$1"
  else
    local dir
    dir=$(command zoxide query -- "$1") || return
    command yazi "$dir"
  fi
}

# ── Git 工作流 ──

# 无 .gitignore 时从模板生成，然后初始化仓库并创建初始提交
ginit() {
  (( $# == 0 )) || { print -u2 -- '用法：ginit'; return 2 }
  if [[ ! -e .gitignore && ! -L .gitignore ]]; then
    local template="$ZDOTDIR/gitignore.template"
    [[ -f "$template" ]] || { print -u2 -- "缺少模板：$template"; return 1 }
    command cp -- "$template" .gitignore || return
    print -r -- '已创建 .gitignore'
  fi
  command git rev-parse --is-inside-work-tree >/dev/null 2>&1 || command git init || return
  command git add -A || return
  command git commit -m '初始提交'
}

# 新建分支并推送
gnew() {
  (( $# == 1 )) || { print -u2 -- '用法：gnew <分支名>'; return 2 }
  git checkout -b "$1" && git push -u origin "$1"
}

# 删除已合并的本地分支（保留 main/master/develop）
gprune-local() {
  git branch --merged | grep -vE '^\*|main$|master$|develop$' | xargs -r git branch -d
}

# 快速提交：add all + commit + push
gacp() {
  local msg="${1:-更新}"
  git add -A && git commit -m "$msg" && git push
}

# 修复上次提交并强推
gfix() {
  git add -A && git commit --amend --no-edit && git push --force-with-lease
}

# ── 文件工具 ──

# 用 Television 选文件，Neovim 打开
vf() {
  local file
  file=$(command tv files) || return
  [[ -n "$file" ]] && command nvim "$file"
}

# 备份名带时间戳，已存在时自动加序号，不覆盖旧备份
bak() {
  [[ -f $1 ]] || return 1
  local base="$1.$(command date +%Y%m%d_%H%M%S)"
  local dst="$base.bak"
  local i=1
  while [[ -e $dst ]]; do
    dst="$base.$i.bak"
    (( i++ ))
  done
  command cp -- "$1" "$dst"
  print -r -- "$dst"
}

# 通用解压
extract() {
  (( $# )) || { print -u2 -- '用法：extract <文件>...'; return 2 }
  for f in "$@"; do
    [[ -f $f ]] || { print -u2 -- "不是文件：$f"; continue }
    case $f in
      *.tar.bz2)   tar xjf "$f" ;;
      *.tar.gz)    tar xzf "$f" ;;
      *.bz2)       bunzip2 "$f" ;;
      *.rar)       unrar x "$f" ;;
      *.gz)        gunzip "$f" ;;
      *.tar)       tar xf "$f" ;;
      *.tbz2)      tar xjf "$f" ;;
      *.tgz)       tar xzf "$f" ;;
      *.zip)       unzip "$f" ;;
      *.Z)         uncompress "$f" ;;
      *.7z)        7z x "$f" ;;
      *)           print -u2 -- "无法识别的格式：$f" ;;
    esac
  done
}

# 压缩为 tar.gz
compress() {
  (( $# >= 2 )) || { print -u2 -- '用法：compress <目标.tar.gz> <源文件/目录>...'; return 2 }
  local dest="$1"; shift
  tar czf "$dest" "$@"
}

# ── 进程管理 ──

# 按名字结束进程（真终端下先确认；PSK_YES=1 或非 TTY 直接执行）
psk() {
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

# 杀掉占用指定端口的进程
pk() {
  (( $# == 1 )) || { print -u2 -- '用法：pk <端口号>'; return 2 }
  local pid
  pid=$(lsof -ti:"$1") || { print -u2 -- "端口 $1 未被占用"; return 1 }
  kill -9 $pid && print -r -- "已杀掉端口 $1 上的进程 $pid"
}

# ── 配置入口 ──

zshrc() { "${EDITOR:-nvim}" "$ZDOTDIR/.zshrc"; }

# ── 系统信息（含管道与引号，故为函数而非 abbr）──

meminfo() {
  vm_stat | perl -ne '/page size of (\d+)/ && $size=$1; /Pages (?:free|inactive|speculative):\s+(\d+)/ && $free+=$1; END { printf "空闲: %.1f GB\n", $free*$size/1024/1024/1024 }'
}

diskinfo() {
  df -h / | tail -1 | awk '{print "使用: " $3 "/" $2 " (" $5 ")"}'
}

# ── 全量更新：单步失败不阻断后续步骤 ──

up() {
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
