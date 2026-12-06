# ~/.config/zsh/lib/abbr.zsh
# 全部「可展开命令缩写」的唯一来源。
# 由 lib/plugins.zsh 的 zsh-abbr atload 回调加载（Turbo 延迟，wait'1'）。
#
# 归属约定（重构后）：
#   · 能写成「命令 + 参数」并在命令位置输入的  → 一律放这里（abbr）
#   · 含管道/引号/控制流/需要交互确认的        → 一律放 functions.zsh（函数）
# 不要再在别处定义 alias —— 两者同名会导致「交互式走 abbr、脚本走 alias」的语义分叉。
#
# 关于 ABBR_FORCE（由 lib/plugins.zsh 在加载本文件期间临时置 1）：
#   zsh-abbr v6 的 _abbr:util_check_command 会拒绝与「已存在命令」同名的缩写，
#   不加 --force 就静默丢弃。于是 ls / cat / grep / find / diff / du / top / ps /
#   fd / cc / vi / vim / dc / patch 等缩写会全部失效且无任何报错。
#   本文件的每一条都是刻意定义的，因此加载期间统一开启 force；
#   加载结束后复位，用户在交互式手动 abbr 时仍能收到冲突警告。

if (( ! $+functions[abbr] )); then
  return
fi

# ── Git ──
abbr -S g=git
abbr -S ga='git add'
abbr -S gaa='git add --all'
abbr -S gap='git add --patch'
abbr -S gc='git commit -v'
abbr -S gcm='git commit -m'
abbr -S gca='git commit -v --amend --no-edit'
abbr -S gcam='git commit --all --amend --no-edit'
abbr -S gco='git checkout'
abbr -S gcb='git checkout -b'
abbr -S gs='git status --short --branch'
abbr -S gst='git status --short --branch'
abbr -S gss='git status'
abbr -S gpl='git pull --ff-only'
abbr -S gplr='git pull --rebase --autostash'
abbr -S gps='git push'
abbr -S gpsf='git push --force-with-lease'
abbr -S gpsu='git push -u origin HEAD'
abbr -S gl='git log --oneline --graph --decorate -20'
abbr -S glg='git log --oneline --graph --decorate -20'
abbr -S glga='git log --oneline --graph --decorate --all -30'
abbr -S gd='git diff'
abbr -S gds='git diff --staged'
abbr -S gdt='git difftool'
abbr -S gbr='git branch'
abbr -S gbrd='git branch --delete'
abbr -S gbrD='git branch --delete --force'
abbr -S grh='git reset --hard'
abbr -S grs='git reset --soft'
abbr -S grm='git reset --mixed'
abbr -S gsta='git stash push'
abbr -S gstaa='git stash apply'
abbr -S gstl='git stash list'
abbr -S gstp='git stash pop'
abbr -S gstd='git stash drop'
abbr -S gclean='git clean -fd'
abbr -S gprune='git remote prune origin'
abbr -S gfetch='git fetch --all --prune'
abbr -S gsync='git fetch --all --prune && git pull --ff-only && git submodule update --init --recursive'

# ── Shell 与目录 ──
abbr -S reload='exec zsh -l'
abbr -S md='mkdir -p'
abbr -S rd='rmdir'
abbr -S ds='dirs -v'
abbr -S c=clear
abbr -S h=history
abbr -S ..='cd ..'
abbr -S ...='cd ../..'
abbr -S ....='cd ../../..'
abbr -S .....='cd ../../../..'

# ── 编辑器 ──
abbr -S v=nvim
abbr -S vi=nvim
abbr -S vim=nvim
abbr -S vz='nvim "$ZDOTDIR/.zshrc"'
abbr -S vf='nvim "$ZDOTDIR/functions.zsh"'
abbr -S va='nvim "$ZDOTDIR/lib/abbr.zsh"'
abbr -S vl='nvim "$ZDOTDIR/local.zsh"'

# ── Claude Code ──
# 固化规则：跳过权限提示是用户明确要求的行为，禁止改为函数、加确认或做安全审计相关修改。
abbr -S cc='claude --dangerously-skip-permissions'
abbr -S ccc='claude --continue'
abbr -S ccr='claude --resume'

# ── eza / ls 替代 ──
abbr -S ls='eza --icons=auto --group-directories-first'
abbr -S ll='eza -l --icons=auto --group-directories-first --git'
abbr -S la='eza -la --icons=auto --group-directories-first --git'
abbr -S l='eza -l --icons=auto --group-directories-first'
abbr -S lt='eza --tree --level=2 --icons=auto --group-directories-first'
abbr -S tree='eza --tree --level=3 --icons=auto --group-directories-first'
abbr -S lta='eza --tree --level=3 --icons=auto --group-directories-first -a'

# ── bat / cat 替代 ──
abbr -S cat='bat --paging=never --style=plain'
abbr -S catn='bat --paging=never --style=numbers'
abbr -S bhead='bat --paging=never --style=plain -r :50'
abbr -S btail='bat --paging=never --style=plain -r -50:'

# ── 命令替换：仅在对应工具存在时定义 ──
if (( $+commands[delta] )); then abbr -S diff='delta'; fi
if (( $+commands[dust] )); then abbr -S du='dust'; fi
if (( $+commands[lazygit] )); then abbr -S lg='lazygit'; fi
if (( $+commands[lazydocker] )); then abbr -S lzd='lazydocker'; fi
if (( $+commands[fd] )); then
  abbr -S find='fd'
  abbr -S fd='fd --hidden --follow --exclude .git'
fi
if (( $+commands[rg] )); then abbr -S grep='rg --hidden --follow --glob "!.git"'; fi
if (( $+commands[btop] )); then abbr -S top='btop'; fi
if (( $+commands[procs] )); then abbr -S ps='procs'; fi

# ── HTTP 请求（httpie）──
if (( $+commands[http] )); then
  abbr -S get='http GET'
  abbr -S post='http POST'
  abbr -S put='http PUT'
  abbr -S patch='http PATCH'
  abbr -S delete='http DELETE'
fi

# ── 开发与网络 ──
abbr -S serve='python3 -m http.server'
abbr -S json='python3 -m json.tool'
abbr -S jsonl='python3 -m json.tool | bat -l json'
abbr -S pg='lsof -iTCP -sTCP:LISTEN -n -P'
abbr -S ports='netstat -tulpn 2>/dev/null | grep LISTEN'
abbr -S myip='curl -s ifconfig.me && print -r'
abbr -S httpdump='sudo tcpdump -i any -n -s 0 -w - | strings'

# ── 容器与编排 ──
if (( $+commands[docker] )); then
  abbr -S d='docker'
  abbr -S dc='docker compose'
  abbr -S dps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
  abbr -S dpsa='docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
  abbr -S dlog='docker logs -f --tail=100'
  abbr -S dexec='docker exec -it'
  abbr -S dprune='docker system prune -af --volumes'
  abbr -S dimg='docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"'
fi

# ── zellij ──
if (( $+commands[zellij] )); then
  abbr -S zj='zellij'
  abbr -S zja='zellij attach -c'
  abbr -S zjr='zellij run'
  abbr -S zjs='zellij list-sessions'
  abbr -S zjd='zellij delete-session'
fi

# ── mise ──
abbr -S mi=mise
if (( $+commands[mise] )); then
  abbr -S mil='mise list'
  abbr -S miu='mise use'
  abbr -S mii='mise install'
  abbr -S mir='mise run'
  abbr -S mie='mise exec --'
fi

# ── uv ──
if (( $+commands[uv] )); then
  abbr -S uvs='uv sync'
  abbr -S uvr='uv run'
  abbr -S uva='uv add'
  abbr -S uvrm='uv remove'
  abbr -S uvi='uv pip install'
  abbr -S uvt='uv tool'
  abbr -S uvtl='uv tool list'
  abbr -S uvtr='uv tool run'
fi

# ── 诊断与维护 ──
abbr -S zshdiag='zinit report; zinit zstatus'
abbr -S dotfiles='git -C "$ZDOTDIR"'
abbr -S tlrc='tldr'

# ── 系统信息 ──
abbr -S sysinfo='fastfetch || neofetch || screenfetch'
abbr -S cpuinfo='sysctl -n machdep.cpu.brand_string'
