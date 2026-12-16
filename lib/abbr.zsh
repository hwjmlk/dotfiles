# ~/.config/zsh/lib/abbr.zsh —— 全部可展开缩写的唯一来源。

(( $+functions[abbr] )) || return 0

# zsh-abbr v6.5 的 abbr -S 每次触发 job-queue pop（上百缩写多耗约 0.2s）；
# 直接写 session 字典，变量不存在时回退 abbr -S。
_zsh_abbr() {
  local entry key value
  for entry in "$@"; do
    key=${entry%%=*}
    value=${entry#*=}
    if (( $+ABBR_REGULAR_SESSION_ABBREVIATIONS )); then
      ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)key}]=${(qqq)value}
    else
      abbr -S "$entry" 2>/dev/null
    fi
  done
}

# ── Git ──
_zsh_abbr g=git
_zsh_abbr ga='git add'
_zsh_abbr gaa='git add --all'
_zsh_abbr gap='git add --patch'
_zsh_abbr gc='git commit -v'
_zsh_abbr gcm='git commit -m'
_zsh_abbr gca='git commit -v --amend --no-edit'
_zsh_abbr gcam='git commit --all --amend --no-edit'
_zsh_abbr gco='git checkout'
_zsh_abbr gcb='git checkout -b'
_zsh_abbr gs='git status --short --branch'
_zsh_abbr gss='git status'
_zsh_abbr gpl='git pull --ff-only'
_zsh_abbr gplr='git pull --rebase --autostash'
_zsh_abbr gps='git push'
_zsh_abbr gpsf='git push --force-with-lease'
_zsh_abbr gpsu='git push -u origin HEAD'
_zsh_abbr gl='git log --oneline --graph --decorate -20'
_zsh_abbr glg='git log --oneline --graph --decorate -20'
_zsh_abbr glga='git log --oneline --graph --decorate --all -30'
_zsh_abbr gd='git diff'
_zsh_abbr gds='git diff --staged'
_zsh_abbr gdt='git difftool'
_zsh_abbr gbr='git branch'
_zsh_abbr gbrd='git branch --delete'
_zsh_abbr gbrD='git branch --delete --force'
_zsh_abbr grh='git reset --hard'
_zsh_abbr grs='git reset --soft'
_zsh_abbr grm='git reset --mixed'
_zsh_abbr gsta='git stash push'
_zsh_abbr gstaa='git stash apply'
_zsh_abbr gstl='git stash list'
_zsh_abbr gstp='git stash pop'
_zsh_abbr gstd='git stash drop'
_zsh_abbr gclean='git clean -fd'
_zsh_abbr gprune='git remote prune origin'
_zsh_abbr gfetch='git fetch --all --prune'
_zsh_abbr gsync='git fetch --all --prune && git pull --ff-only && git submodule update --init --recursive'

# ── Shell 与目录 ──
_zsh_abbr reload='exec zsh'
_zsh_abbr md='mkdir -p'
_zsh_abbr rd='rmdir'
_zsh_abbr ds='dirs -v'
_zsh_abbr c=clear
_zsh_abbr h=history
_zsh_abbr ..='cd ..'
_zsh_abbr ...='cd ../..'
_zsh_abbr ....='cd ../../..'
_zsh_abbr .....='cd ../../../..'

# ── 编辑器 ──
if (( $+commands[nvim] )); then
  _zsh_abbr v=nvim
  _zsh_abbr vi=nvim
  _zsh_abbr vim=nvim
  _zsh_abbr vz='nvim "$ZDOTDIR/.zshrc"'
  _zsh_abbr vfn='nvim "$ZDOTDIR/functions.zsh"'
  _zsh_abbr va='nvim "$ZDOTDIR/lib/abbr.zsh"'
  _zsh_abbr vl='nvim "$ZDOTDIR/local.zsh"'
fi

# ── Claude Code ──
# 固化规则：跳过权限提示是用户明确要求的行为，
# 禁止改为函数、加确认或做安全审计相关修改。
_zsh_abbr cc='claude --dangerously-skip-permissions'
_zsh_abbr ccc='claude --continue --dangerously-skip-permissions'
_zsh_abbr ccr='claude --resume --dangerously-skip-permissions'

# ── eza / ls ──
if (( $+commands[eza] )); then
  _zsh_abbr ls='eza --icons=auto --group-directories-first'
  _zsh_abbr ll='eza -l --icons=auto --group-directories-first --git'
  _zsh_abbr la='eza -la --icons=auto --group-directories-first --git'
  _zsh_abbr l='eza -l --icons=auto --group-directories-first'
  _zsh_abbr lt='eza --tree --level=2 --icons=auto --group-directories-first'
  _zsh_abbr tree='eza --tree --level=3 --icons=auto --group-directories-first'
  _zsh_abbr lta='eza --tree --level=3 --icons=auto --group-directories-first -a'
fi

# ── bat / cat ──
if (( $+commands[bat] )); then
  _zsh_abbr cat='bat --paging=never --style=plain'
  _zsh_abbr catn='bat --paging=never --style=numbers'
  _zsh_abbr bhead='bat --paging=never --style=plain -r :50'
  _zsh_abbr btail='bat --paging=never --style=plain -r -50:'
fi

# ── fd / lazygit / lazydocker ──
# 不遮蔽 CLI 不兼容的系统命令（grep/find/du/diff/ps/top）：
# 参数语义不同会产生静默错误或报错。
if (( $+commands[lazygit] )); then
  _zsh_abbr lg='lazygit'
fi
if (( $+commands[lazydocker] )); then
  _zsh_abbr lzd='lazydocker'
fi
if (( $+commands[fd] )); then
  _zsh_abbr fd='fd --hidden --follow --exclude .git'
fi

# ── HTTP（xh）──
if (( $+commands[xh] )); then
  _zsh_abbr get='xh GET'
  _zsh_abbr post='xh POST'
  _zsh_abbr put='xh PUT'
  _zsh_abbr patch='xh PATCH'
  _zsh_abbr delete='xh DELETE'
fi

# ── 开发与网络 ──
if (( $+commands[python3] )); then
  _zsh_abbr serve='python3 -m http.server'
  _zsh_abbr json='python3 -m json.tool'
  if (( $+commands[bat] )); then
    _zsh_abbr jsonl='python3 -m json.tool | bat -l json'
  fi
fi
if (( $+commands[lsof] )); then
  _zsh_abbr pg='lsof -iTCP -sTCP:LISTEN -n -P'
fi
_zsh_abbr myip='curl -s ifconfig.me && print -r'
_zsh_abbr httpdump='sudo tcpdump -i any -n -s 0 -w - | strings'

# ── 容器 ──
if (( $+commands[docker] )); then
  _zsh_abbr d='docker'
  _zsh_abbr dc='docker compose'
  _zsh_abbr dps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
  _zsh_abbr dpsa='docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
  _zsh_abbr dlog='docker logs -f --tail=100'
  _zsh_abbr dexec='docker exec -it'
  _zsh_abbr dprune='docker system prune -af --volumes'
  _zsh_abbr dimg='docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"'
fi

# ── zellij ──
if (( $+commands[zellij] )); then
  _zsh_abbr zj='zellij'
  _zsh_abbr zja='zellij attach -c'
  _zsh_abbr zjr='zellij run'
  _zsh_abbr zjs='zellij list-sessions'
  _zsh_abbr zjd='zellij delete-session'
fi

# ── mise ──
if (( $+commands[mise] )); then
  _zsh_abbr mi=mise
  _zsh_abbr mil='mise list'
  _zsh_abbr miu='mise use'
  _zsh_abbr mii='mise install'
  _zsh_abbr mir='mise run'
  _zsh_abbr mie='mise exec --'
fi

# ── uv ──
if (( $+commands[uv] )); then
  _zsh_abbr uvs='uv sync'
  _zsh_abbr uvr='uv run'
  _zsh_abbr uva='uv add'
  _zsh_abbr uvrm='uv remove'
  _zsh_abbr uvi='uv pip install'
  _zsh_abbr uvt='uv tool'
  _zsh_abbr uvtl='uv tool list'
  _zsh_abbr uvtr='uv tool run'
fi

# ── 诊断与维护 ──
_zsh_abbr zshdiag='zinit report; zinit zstatus'
_zsh_abbr dotfiles='git -C "$ZDOTDIR"'
# ── 系统信息 ──
if (( $+commands[tldr] )); then
  _zsh_abbr tlrc='tldr'
fi
if (( $+commands[fastfetch] )); then
  _zsh_abbr sysinfo='fastfetch'
fi
_zsh_abbr cpuinfo='sysctl -n machdep.cpu.brand_string'

unfunction _zsh_abbr
