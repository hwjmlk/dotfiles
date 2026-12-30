# ~/.config/zsh/lib/abbr.zsh —— 全部可展开缩写的唯一来源。

# 用户文件持久化已在 plugins.zsh 中关闭（ABBR_USER_ABBREVIATIONS_FILE 指向只读空文件 abbr-empty-user）。
# 公开关联数组 _ZSH_ABBR_MAP 是缩写的普通键值视图（单一数据源）：既用于生成 zsh-abbr 的 qqq session 字典，
# 也直接供 lib/ysu-abbr.zsh 与 smoke 查询（不必解码插件内部的 qqq 格式）。
typeset -gA _ZSH_ABBR_MAP=()

# 缩写直接写入 zsh-abbr 的 session 字典，避免同名命令检查。
_zsh_abbr() {
  local entry key value
  for entry in "$@"; do
    key=${entry%%=*}
    value=${entry#*=}
    _ZSH_ABBR_MAP[$key]="$value"
    ABBR_REGULAR_SESSION_ABBREVIATIONS[${(qqq)key}]=${(qqq)value}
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
_zsh_abbr gl='git log --oneline --decorate -20'
_zsh_abbr glg='git log --oneline --graph --decorate -20'
_zsh_abbr glga='git log --oneline --graph --decorate --all -30'
_zsh_abbr gd='git diff'
_zsh_abbr gds='git diff --staged'
_zsh_abbr gdt='git -c diff.external=difft diff'
_zsh_abbr gbr='git branch'
_zsh_abbr gbrd='git branch --delete'
_zsh_abbr gbrD='git branch --delete --force'
_zsh_abbr grh='git reset --hard'
_zsh_abbr grs='git reset --soft'
_zsh_abbr grmx='git reset --mixed'
_zsh_abbr grbi='git rebase -i'
_zsh_abbr gsta='git stash push'
_zsh_abbr gstaa='git stash apply'
_zsh_abbr gstl='git stash list'
_zsh_abbr gstp='git stash pop'
_zsh_abbr gstd='git stash drop'
_zsh_abbr gclean='git clean -fd'
_zsh_abbr gprune='git remote prune origin'
_zsh_abbr gfetch='git fetch --all --prune'
_zsh_abbr gup='git fetch --all --prune && git pull --ff-only && git submodule update --init --recursive'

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
# 配置路径统一用 $ZSH_CONF_DIR 解析（不受外部终端集成临时改写 ZDOTDIR 影响）。
_zsh_abbr v=nvim
_zsh_abbr vi=nvim
_zsh_abbr vim=nvim
_zsh_abbr vz='nvim "$ZSH_CONF_DIR/.zshrc"'
_zsh_abbr vfn='nvim "$ZSH_CONF_DIR/functions.zsh"'
_zsh_abbr va='nvim "$ZSH_CONF_DIR/lib/abbr.zsh"'
_zsh_abbr vl='nvim "$ZSH_CONF_DIR/local.zsh"'
# 全局 mise 配置（软链到仓库 mise/config.toml）
_zsh_abbr vm='nvim "$ZSH_CONF_DIR/mise/config.toml"'

# ── Claude Code ──
# 固定缩写，直接展开为既定命令。
_zsh_abbr cc='claude --dangerously-skip-permissions'
_zsh_abbr ccc='claude --continue --dangerously-skip-permissions'
_zsh_abbr ccr='claude --resume --dangerously-skip-permissions'

# ── eza / ls ──
_zsh_abbr ls='eza --icons=auto --group-directories-first'
_zsh_abbr ll='eza -l --icons=auto --group-directories-first --git'
_zsh_abbr la='eza -la --icons=auto --group-directories-first --git'
_zsh_abbr l='eza -l --icons=auto --group-directories-first'
_zsh_abbr lt='eza --tree --level=2 --icons=auto --group-directories-first'
_zsh_abbr tree='eza --tree --level=3 --icons=auto --group-directories-first'
_zsh_abbr lta='eza --tree --level=3 --icons=auto --group-directories-first -a'

# ── bat / cat ──
_zsh_abbr cat='bat --paging=never --style=plain'
_zsh_abbr catn='bat --paging=never --style=numbers'
_zsh_abbr bhead='bat --paging=never --style=plain -r :50'
_zsh_abbr btail='bat --paging=never --style=plain -r -50:'

# ── ov（日志 / 表格查看器）──
_zsh_abbr ovf='ov -f'
_zsh_abbr ovc='ov -c'

# ── fd / lazygit / lazydocker ──
# 系统命令本体不设缩写；参数版与交互工具使用独立名称。
_zsh_abbr lg='lazygit'
_zsh_abbr lzd='lazydocker'
_zsh_abbr fdh='fd --hidden --follow --exclude .git'

# ── HTTP（xh）──
_zsh_abbr get='xh GET'
_zsh_abbr post='xh POST'
_zsh_abbr put='xh PUT'
_zsh_abbr xpatch='xh PATCH'
_zsh_abbr delete='xh DELETE'

# ── 开发与网络 ──
# 注：管道/组合命令类缩写仅限无参调用（展开后接参数会拼到最后一条命令上）；
# 需要传文件参数的 JSON 高亮已做成 functions.zsh 中的 jsonl() 函数。
_zsh_abbr serve='python3 -m http.server'
_zsh_abbr json='python3 -m json.tool'
_zsh_abbr pg='lsof -iTCP -sTCP:LISTEN -n -P'
_zsh_abbr myip='curl -s ifconfig.me && print -r'
_zsh_abbr httpdump='sudo tcpdump -i any -n -s 0 -w - | strings'

# ── 容器 ──
_zsh_abbr d='docker'
_zsh_abbr dco='docker compose'
_zsh_abbr dps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
_zsh_abbr dpsa='docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
_zsh_abbr dlog='docker logs -f --tail=100'
_zsh_abbr dcl='docker compose logs -f --tail=100'
_zsh_abbr dcup='docker compose up -d'
_zsh_abbr dexec='docker exec -it'
_zsh_abbr dprune='docker system prune -af --volumes'
_zsh_abbr dimg='docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"'

# ── zellij ──
_zsh_abbr zj='zellij'
_zsh_abbr zja='zellij attach -c'
_zsh_abbr zjr='zellij run'
_zsh_abbr zjs='zellij list-sessions'
_zsh_abbr zjd='zellij delete-session'

# ── mise ──
_zsh_abbr mi=mise
_zsh_abbr mil='mise list'
_zsh_abbr miu='mise use'
_zsh_abbr mii='mise install'
_zsh_abbr mir='mise run'
_zsh_abbr mie='mise exec --'

# ── uv ──
_zsh_abbr uvs='uv sync'
_zsh_abbr uvr='uv run'
_zsh_abbr uva='uv add'
_zsh_abbr uvrm='uv remove'
_zsh_abbr uvi='uv pip install'
_zsh_abbr uvt='uv tool'
_zsh_abbr uvtl='uv tool list'
_zsh_abbr uvtr='uv tool run'

# ── GitHub CLI（gh）──
_zsh_abbr ghpr='gh pr'
_zsh_abbr ghis='gh issue'
_zsh_abbr ghr='gh repo'
_zsh_abbr ghs='gh status'

# ── 搜索与数据处理 ──
_zsh_abbr rgi='rg --hidden --follow'
_zsh_abbr rgf='rg --files --hidden'
_zsh_abbr jqj='jaq'
_zsh_abbr jqc='jaq -c'
_zsh_abbr yaml='yq'

# ── 下载 ──
_zsh_abbr wg='wget'
_zsh_abbr wgc='wget -c'

# ── Java 生态 ──
_zsh_abbr mvnq='mvn -q'
_zsh_abbr gr='gradle'
_zsh_abbr jver='java -version'

# ── 诊断与维护 ──
_zsh_abbr zshdiag='zinit report; zinit zstatus'
_zsh_abbr dotfiles='git -C "$ZSH_CONF_DIR"'
_zsh_abbr tlrc='tldr'
_zsh_abbr sysinfo='fastfetch'
_zsh_abbr cpuinfo='sysctl -n machdep.cpu.brand_string'

unfunction _zsh_abbr
