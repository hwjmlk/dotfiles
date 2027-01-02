# Zsh 配置

一套可安装的 Zsh 配置：zinit 管理插件与补全，Brewfile 声明系统工具，mise 管理语言运行时与仓库门禁工具。配置集中在 `~/.config/zsh`，由 `~/.zshenv`（软链）接管 `ZDOTDIR` 后加载。

## 架构：两个入口文件

这是本配置最重要的设计决定 —— **没有 `.zprofile`**。

```text
~/.zshenv  → 软链到 ~/.config/zsh/.zshenv     唯一必需的家目录入口

~/.config/zsh/
├── .zshenv        所有 zsh 进程（含脚本、子进程）读取
│                  XDG / ZDOTDIR / ZSH_CONF_DIR / PATH / fpath / EDITOR / 工具 XDG 落点 / local.zsh
│                  硬约束：零外部命令、零输出、幂等
├── .zshrc         仅交互式 shell 读取
│                  init-cache → core → zinit → completion → plugins
│                  → env-hooks → tools → functions → starship → secrets
├── starship.toml  提示符配置（由 .zshenv 的 STARSHIP_CONFIG 指向，仓库为唯一来源）
├── mise/config.toml 全局 mise 运行时配置（软链自 ~/.config/mise/config.toml，7d 发布冷静期）
└── lib/
    ├── init-cache.zsh  _zsh_cached_init（外部工具 init 输出缓存，须最先加载）
    ├── core.zsh        核心选项、历史、目录栈、通用键位与基础 widget
    ├── completion.zsh  补全系统（compinit + dump 新鲜度检查、carapace、fzf-tab）
    ├── plugins.zsh     zinit 插件（视觉类 Turbo 延迟；全部插件 ver pin 到已验证 commit）
    ├── abbr.zsh        全部可展开缩写（唯一来源；公开关联数组 _ZSH_ABBR_MAP 供 YSU/smoke 查询）
    ├── env-hooks.zsh   mise activate（经 _ZSH_INIT_CACHE_FILTER 去 PATH 快照缓存，同步加载）
    ├── ysu-abbr.zsh    YSU wrapper（记录展开键防自指，O(1) 查表提醒，跳过 1 字符缩写降噪）
    └── tools.zsh       zoxide / tv / lazygit / zellij 集成
```

### 为什么不用 `.zprofile`

登录环境（PATH、fpath、EDITOR、密钥）如果放在 `.zprofile`，**只有登录 shell 能读到**。
IDE 集成终端、子 shell、脚本全部会丢失这些变量 —— 而 `fpath` 不会被导出，
连登录 shell 派生的子 shell 都会丢掉 Homebrew 补全目录与 mise 的 `chpwd` hook。

所有幂等、无外部命令的设置都放在 `.zshenv`，**登录与非登录 shell 行为完全一致**，
启动耗时也一致（约 0.09–0.11s，见下文「启动优化」）。

需要外部命令的 `mise activate` 不能放 `.zshenv`（非交互脚本每次启动都要读），
放在 `lib/env-hooks.zsh` 中**仅对交互 shell 同步加载**（并对输出做缓存）。
不走 Turbo 延迟的原因：zinit 的 Turbo 任务在 `zsh -i -c` 下不会派发，会导致脚本或工具链里
`JAVA_HOME` 缺失。同步加载后首 prompt 与 `zsh -i -c` 都立即可用。
非交互脚本仍由 `.zshenv` 放进 PATH 的 mise shims 提供基础运行时。

> **NO_GLOBAL_RCS**：`.zshenv` 用 `setopt NO_GLOBAL_RCS` 阻止 macOS 的 `/etc/zprofile` 重排 PATH。
> `lib/core.zsh` 补回 `disable log`（避免 zsh 内建 `log` 遮蔽 `/usr/bin/log`）、`COMBINING_CHARS`、
> terminfo 的 Home/End/Delete 绑定，以及 `↑`/`↓`/`^P`/`^N` 一致的按前缀搜索历史；
> `.zshrc` 在 `TERM_PROGRAM` 有对应系统文件时 `source /etc/zshrc_$TERM_PROGRAM`
> （macOS 下即 Apple Terminal 的 OSC 7 / 会话恢复集成），并临时把 ZDOTDIR 指向
> `$XDG_STATE_HOME/zsh`，使会话状态落在数据目录而非配置仓库。
> 终端集成（cmux/Ghostty 等）即使通过临时改写 `ZDOTDIR` 注入，也会先恢复真实 `ZDOTDIR`；
> 仓库内部路径一律基于 `ZSH_CONF_DIR`（在 `.zshenv` 中由 `${(%):-%x}` 真实路径解析），与 `ZDOTDIR` 解耦。

## 启动链路

```text
所有 zsh 进程：  .zshenv（XDG / ZSH_CONF_DIR / ZDOTDIR / PATH 清洗与兜底 / fpath / local.zsh）
交互式 shell：   .zshenv → .zshrc
                    ├─ lib/init-cache.zsh + lib/core.zsh
                    ├─ Apple Terminal 会话集成（局部 ZDOTDIR）
                    ├─ zinit 引导（COMPINIT_OPTS=-C、ZPFX 指向缓存目录避免 polaris 污染 PATH）
                    ├─ lib/completion.zsh（zstat 检查 dump 新鲜度 + carapace 缓存初始化）
                    ├─ lib/plugins.zsh（Turbo 视觉插件 + 同步 zsh-abbr）
                    ├─ lib/env-hooks.zsh（同步 mise activate 缓存）
                    ├─ lib/tools.zsh（zoxide / tv / lazygit / zellij 集成，均走缓存）
                    ├─ functions.zsh
                    ├─ starship 初始化（_zsh_cached_init 缓存）
                    └─ source ~/.config/zsh-secrets/secrets.zsh（仅交互 shell 加载密钥）
```

## 缩写与函数的归属约定

| 类型 | 位置 | 判据 |
|---|---|---|
| 可展开缩写 | `lib/abbr.zsh` | 单行、无参数校验、无分支；管道/组合命令仅限无参调用（带参数会拼到最后一条命令上，如 `jsonl` 用函数） |
| 函数 | `functions.zsh` | 需要参数校验、循环、交互确认、case 分支、多行逻辑，或需要接收文件参数的管道封装（如 `jsonl`） |

**不要在 `functions.zsh` 里定义 alias。** 同一个词同时存在 abbr 与 alias 时，
交互式走 abbr 展开、脚本走 alias 展开，会造成静默的语义分叉。

> **关键机制**：`lib/abbr.zsh` 直接写入 zsh-abbr 的 session 字典，
> 不经过同名命令检查。`ls`/`cat`/`cc`/`vi`/`vim` 等交互式覆盖因此立即可用，
> 缩写集中在单文件维护。

## 日常用法

| 命令 | 作用 |
|---|---|
| `reload`（abbr） | `exec zsh`，重载配置 |
| `take <目录>...` | 平级创建全部目录（不嵌套）并进入最后一个参数目录 |
| `y [目录或查询]` | yazi；非目录参数走 zoxide 查询，退出后父 shell `cd` 跟随 yazi 最后所在目录 |
| `vf` | 用 Television 选文件，用 `$EDITOR`（默认 nvim）打开 |
| `conf [查询...]` | 常用配置文件清单（fzf + bat 预览；多词空格 AND 过滤，如 `conf zsh lib`；密钥与 `.ssh`/`.netrc` 等敏感路径自动禁用预览与 `Ctrl+O` 系统打开；`Ctrl+Y` 复制路径；`local.zsh` 可用 `CONF_EXTRA_FILES` 追加文件、`CONF_NO_PREVIEW` 追加禁预览模式） |
| `vfn` | 直接打开 `functions.zsh`（abbr） |
| `vz` | 用 nvim 打开 `.zshrc`（abbr） |
| `vm` | 用 nvim 打开全局 mise 配置（abbr） |
| `bak <file>` | 时间戳备份，冲突时追加序号 |
| `ginit` | 在空仓库根目录创建初始提交；无 `.gitignore` 时从模板生成；暂存 >200 文件或含 >50MB 大文件时确认/拦截 |
| `gnew <分支名>` | 新建分支并推送 |
| `gacp [msg]` | add all + commit + push；未提供提交信息时需交互确认（非交互拒绝），提交前显示暂存统计 |
| `gfix` | 修复上次提交并强推；拒绝在 `main`/`master` 上执行 |
| `gprune-local [基准分支]` | 删除已合并的本地分支，默认以 `main` 为基准（无则退到 `master`/`HEAD`），保留当前分支 |
| `up [--verify]` | 依次更新 Homebrew、mise（`--bump` 更新精确版本并写回配置）、uv（Python 与工具）、tldr；zinit 与全部插件均已锁定，不自动更新；单步失败不中断并汇总；`--verify` 在更新成功后跑完整 lint + smoke |
| `psk <pattern>` | `pgrep -f` 匹配并发送 SIGTERM，TTY 下确认，非交互拒绝（`ZSH_KILL_YES=1` 显式跳过）；发送后轮询确认退出，超时返回非零 |
| `pk [-9] <端口>` | 只结束监听该端口的 TCP LISTEN 进程（`lsof -sTCP:LISTEN`），默认 SIGTERM，`-9` 用 SIGKILL，TTY 下确认，非交互拒绝（`ZSH_KILL_YES=1` 显式跳过）；发送信号后以存活轮询为准（`ps` 失败时回退 `kill -0`），进程真正退出才报“已结束”（默认最多等 2000ms，`ZSH_KILL_TIMEOUT_MS` 须为非负整数毫秒，`PK_TIMEOUT_MS` 兼容），未退出则提示并返回非零 |
| `extract` / `compress` | 按扩展名解压（tar 各压缩格式统一由 `tar xf` 自动识别，另支持 bz2/gz/zip/7z/rar/Z；不支持 `.zst`）/ 压缩为 tar.gz；`extract` 任一文件失败会返回非零 |
| `jsonl [文件]` | 优先 `jaq .`（未安装则回退 `python3 -m json.tool`）格式化 JSON 后用 `bat` 高亮（支持文件参数与 stdin；`PIPE_FAIL` 保证管道错误不被掩盖） |
| `bid <应用名>` | 通过 AppleScript 查询 macOS 应用 Bundle ID |
| `zshdiag`（abbr） | 输出 zinit report 与状态 |
| `meminfo` / `diskinfo` | 内存 / 磁盘信息 |

Git 缩写（`g`/`gs`/`gss`/`gco`/`gpl`/`gps` 等）、`ls`/`cat` 的默认参数，以及
`d`/`dco`/`zj`/`mi`/`uv*` 等同类命令缩写全部在 `lib/abbr.zsh`。
**不遮蔽** CLI 参数不兼容的系统命令：`rg`/`dust`/`delta`/`procs`/`btop` 与 `fd` 本体直接使用即可
（否则 `grep -rn` 会变成 `rg -r n` 静默替换文本，`find -name`/`du -sh`/`diff -u` 会报错）；
`fd` 的默认参数版使用 `fdh`。GNU 工具（coreutils / gnu-sed / gnu-tar）以 `g` 前缀命令直接调用，缩写体系不占用这些命令名。

`gdt` 走 `git -c diff.external=difft diff`，由 difftastic 渲染差异；`gl`/`glg`/`glga` 分别是简洁列表、带图列表、全分支列表。

### 提示符

极简一行：`…/app  main  ➜`，只有目录、分支、指针；配置由 `.zshenv` 的
`STARSHIP_CONFIG` 指向本仓库 `starship.toml`，仓库是唯一来源。

颜色目前用 `#rrggbb`：不认 24-bit 的终端会把 `38;2;r;g;b` 里的 `r` 当 256 色索引，
整行会变成同一个颜色；遇到这种情况把 style 换成 16 色名字（`blue`/`green`/`bright-black`）。

**启动优化**：zoxide / tv / starship / carapace 的 init 输出与 `mise activate` 脚本统一经
`_zsh_cached_init` 缓存在 `~/.cache/zsh/init/`（按二进制 mtime 失效，升级后自动重建；mise 缓存通过
`_ZSH_INIT_CACHE_FILTER` 过滤钩子剔除固化的 `export PATH=` / `__MISE_ORIG_PATH` 快照行，避免跨会话覆盖当前 PATH）。
`compinit` 用 `-C` 跳过 `compaudit` 目录权限扫描（本机审计无告警），
dump 新鲜度由 `lib/completion.zsh` 用 `zstat` 对比 Homebrew `site-functions` 目录 mtime 保证，
过期即删旧 dump 强制重建。
carapace 覆盖 1000+ 顶层命令，输出含 `compdef`，须在 `compinit` 之后加载并缓存。

交互启动约 **0.09–0.11s**（含 `zsh -i -c` 下即时的 `JAVA_HOME` 环境）。
视觉类插件用 Turbo `wait'0'` 延迟到首 prompt 前加载（YSU 同样用 `ver` 锁定 commit，因其内部函数被 `ysu-abbr` 依赖）；`zsh-abbr` 保持同步（`ver` 锁定 commit），缩写直接写入 session 字典。

需要定位启动耗时可用：`ZSH_PROFILE=1 zsh -i -c zprof`。

## 安装

只支持 **Apple Silicon macOS + Homebrew**。

```sh
git clone <repo> ~/.config/zsh
~/.config/zsh/install.sh            # 完整流程（zinit 版本对齐 + 预热 + shuck/rumdl + smoke）
~/.config/zsh/install.sh --dry-run  # 只打印动作，不写盘，不要求已装 Homebrew
```

脚本只软链 `~/.zshenv`（唯一家目录入口）与全局 `~/.config/mise/config.toml`（原文件自动备份为带时间戳的 `.pre-repo.<时间戳>.bak`）、
创建 `local.zsh`（权限 600）与只读空文件 `$XDG_STATE_HOME/zsh/abbr-empty-user`（权限 444）、
安装 Brewfile 工具与 mise 工具、用 `uv` 安装默认 Python 3.13 与常驻工具（ruff、basedpyright、yamllint、fonttools）、
获取并锁定 zinit `v3.17.2`（`ZINIT_VERSION` 变量）、预热插件缓存
（通过 precmd 末尾 sentinel 精确等待 Turbo 任务派发完成），最后验证 `ZDOTDIR` 交接、跑完整 lint（shuck + rumdl）与 smoke。

> 工具按职责分归：`Brewfile` 声明系统/终端工具（git、eza、bat、carapace、docker 等）与 macOS 系统增强 cask（`syscl/tap/nolive`），
> `mise/config.toml`（软链到 `~/.config/mise/config.toml`）管理非 Python 运行时与开发工具链
> （node、java、bun、deno、uv 及 format/lint/LSP 等），其中 `minimum_release_age = "7d"` 提供
> 7 天供应链冷静期；Python 解释器与 Python 工具（ruff、basedpyright、yamllint、fonttools）
> 由 `uv` 管理，不走 mise。仓库的 `mise.toml` 只声明门禁工具 `shuck` 与 `rumdl`；所有 mise 工具均锁定精确版本，`up` 通过 `mise upgrade --bump` 统一升级并写回配置。
>
> 脚本**不对核心配置做 `zcompile`**：zsh `source` 时只要同名源文件存在就读源文件，
> `.zwc` 不会生效，因此只对 zinit 自身的脚本做预编译。

### macOS 系统增强：NoLive

`Brewfile` 通过第三方 tap `syscl/tap` 声明 cask `nolive`，用于隐藏 macOS 27.3+ Protection Override 的
Live Activities 与菜单栏回退图标。`install.sh` 会在 `brew bundle` 前执行 `brew trust syscl/tap`（幂等）；
cask 安装后还需一次性初始化与授权（可能弹出系统授权框，仅需 Control Center 偏好项的受限访问，**无需完全磁盘访问权限**）：

```sh
nolive install   # 安装并启动后台 LaunchAgent
nolive grant     # 授予 Control Center 偏好项访问并应用到运行中的 LaunchAgent
nolive status    # 查看 macOS API / allowlist / LaunchAgent / 各客户端隐藏状态
```

日常可用 `nolive hide [CLIENT_ID...]` / `nolive show [CLIENT_ID...]` 临时隐藏或恢复指定（或全部）客户端，
`nolive stop` 暂停后台守护，`nolive uninstall` 停止守护并还原 Control Center allowlist。

## 本地设置

`local.zsh` 由 `.zshenv` 加载 —— **每个 zsh 进程（含脚本、子进程）都能读到**，
只适合放非敏感的机器专用变量或额外 PATH（如本机 `~/.kiri/bin`）。该文件已被 `.gitignore` 排除，模板见 `local.zsh.example`。
额外 PATH 需要优先于 Homebrew/系统目录时用前置写法 `path=("$HOME/.kiri/bin" $path)`（`path+=` 追加会被遮蔽，例如 Kiri 的 docker shim 会被 `/opt/homebrew/bin/docker` 抢先）。

硬约束：`local.zsh` **不得放密钥**、**不得产生任何输出**（会破坏管道语义与提示符渲染），
**不得调用外部命令**（`.zshenv` 每个进程都读，fork 会拖慢脚本）。

**密钥存放**：API Key 等敏感凭据放在 `~/.config/zsh-secrets/secrets.zsh`（目录权限 `700`、文件权限 `600`，
内容形如 `export TAVILY_API_KEY='...'`），由 `.zshrc` 末尾仅在**交互 shell** 加载；
加载前用 `zstat` 校验权限，group/other 有任何权限位时告警并跳过加载（不会静默泄漏）。
这样非交互 `zsh` 脚本不携带密钥环境变量，而交互终端内启动的子进程可正常继承。

## 测试

```zsh
mise run lint        # shuck check + rumdl check（Markdown 规则见 .rumdl.toml；ShellCheck 不支持 Zsh 故未用）
mise run test_unit   # 纯逻辑/mock 单元测试（CI 可运行，无真实工具链/密钥依赖）
mise run test        # ZDOTDIR=$PWD zsh test/smoke.zsh（本机完整验收，见下）
mise run update      # 调用 functions.zsh 的 up（可用 zsh -c 'source functions.zsh; up --verify' 追加验证）

CI（`.github/workflows/ci.yml`，macOS）跑 `mise run lint`、`mise run test_unit` 与 `zsh -n` 语法检查；完整 smoke 依赖本机已装工具链/软链/secrets，只在本机跑。更新依赖统一走 `up` 函数（见上表）。
```

smoke 测试（只读交互断言合并进单个 `zsh -i` 探针以控制耗时）覆盖：文件与语法完整性、外部 `ZDOTDIR` 干扰下
`ZSH_CONF_DIR` 正确解析、全局 mise 配置软链、**三种 shell 的 PATH/fpath/EDITOR 一致性**（含最小 PATH 保序与空 PATH 兜底）、
密钥分层（非交互无密钥哨兵、交互加载 secrets.zsh——用 `_ZSH_SECRETS_LOADED` 哨兵变量判断、不硬编码具体密钥名，密钥文件缺失时自动按无密钥预期断言）、
`zsh -i -c` 下 `JAVA_HOME` 就绪与 mise/zoxide hook 精确计数、`Alt+1` 与 `Ctrl+A` 键位绑定、
`pk` 安全回归（mock `lsof` 验证只杀 TCP LISTEN 进程、不误杀客户端连接、拒绝非法端口、非交互未确认拒绝执行、`ps` 失败时回退 `kill -0` 判定存活）、
`zsh-abbr` 只读空文件持久化禁用（含启动时强制恢复 444）、`_ZSH_ABBR_MAP` 与 session 字典同步、与系统命令同名的缩写生效、abbr 展开结果、缩写同名与重复展开检查、
YSU 展开键捕获（`abbr-expand-line` wrapper）、带参数防自指（如 `gs -s`）、手敲提醒、1 字符缩写（`g→git`）降噪与 `YSU_IGNORED_ALIASES` 过滤、
`_zsh_cached_init` 过滤钩子（去 PATH 快照行、失败不落盘、钩子函数体变化使缓存 key 失效）、`NO_GLOBAL_RCS` 下 `log` 不被内建遮蔽、交互启动无 stderr 输出、
`_zsh_path_reset` 保序（前置目录不被降级）、`Alt+N` 跳转语义（`cd -N` 与 `dirs -v` 对齐）、
`abbr-empty-user` 重建即为 444、`conf` 文件清单去重与 `CONF_EXTRA_FILES`/`CONF_NO_PREVIEW` 行为（含敏感路径禁用预览）、`ginit` 大批量文件提示不误报、`extract` 失败返回非零、`tar.xz` 与以 `-` 开头文件名支持、`jsonl` 文件参数与 stdin 往返、
`.zshenv` 缺 local.zsh 时的 `set -e` 兼容、`up` 不更新锁定插件且 `--verify` 跑 lint/test、`gprune-local` 的 main 基准语义、
以及 `meminfo`/`bak`/`take`/`compress`/`extract`/`ginit` 的行为检查。
测试把 `XDG_STATE_HOME`（HISTFILE）与 `XDG_CACHE_HOME`（dump/init 缓存）隔离到临时目录，开头还会强制重设被宿主终端注入的 `XDG_*`/`MISE_*`（如桌面客户端把路径指向自身目录），并在首尾对比真实 `~/.local/state/zsh/history` 的大小与前缀哈希（容忍外层终端并发追加、拒绝改写已有内容），确保**零污染真实历史与缓存**。
工具缺失会判为失败，目录与入口文件异常会给出提示。

## 缩写速查

### 参数默认缩写

| 缩写 | 展开结果 | 工具 |
|---|---|---|
| `ls` `ll` `la` `l` `lt` `tree` `lta` | 常用参数版 | eza |
| `cat` `catn` `bhead` `btail` | `bat` 各风格 | bat |
| `ovf` `ovc` | `ov -f` 跟随日志 / `ov -c` 列模式 | ov |
| `fdh` | `fd --hidden --follow --exclude .git` | fd |
| `get` `post` `put` `xpatch` `delete` | `xh GET` 等方法缩写 | xh |
| `lg` / `lzd` | `lazygit` / `lazydocker` | 对应工具 |
| `d` `dco` `dps` `dpsa` `dlog` `dcl` `dcup` `dexec` `dimg` | docker 系列 | docker |
| `zj` `zja` `zjr` `zjs` `zjd` | zellij 系列 | zellij |
| `mi` `mil` `miu` `mii` `mir` `mie` | mise 系列 | mise |
| `uvs` `uvr` `uva` `uvrm` `uvi` `uvt` `uvtl` `uvtr` | uv 系列 | uv |
| `ghpr` `ghis` `ghr` `ghs` | `gh pr` / `issue` / `repo` / `status` | gh |
| `rgi` `rgf` | `rg --hidden --follow` / `rg --files --hidden` | ripgrep |
| `jqj` `jqc` | `jaq` / `jaq -c` | jaq |
| `yaml` | `yq` | yq |
| `wg` `wgc` | `wget` / `wget -c` | wget |
| `gr` `jver` `mvnq` | `gradle` / `java -version` / `mvn -q` | Java 生态 |

### Git 缩写

`g` `ga` `gaa` `gap` `gc` `gcm` `gco` `gcb` `gs` `gss`
`gpl` `gps` `gpsu` `gl` `glg` `glga` `gd` `gds` `gdt` `gbr` `gbrd`
`grs` `grmx` `grbi` `gsta` `gstaa` `gstl` `gstp` `gstd` `gprune` `gfetch` `gup`

> `gs` 是 `git status --short --branch`；完整版用 `gss`。

### 危险操作（函数，执行前确认）

| 命令 | 行为 |
|---|---|
| `gclean` / `grh` | `git clean -fd` / `git reset --hard` |
| `gbrD` / `gpsf` | 强制删除本地分支 / `git push --force-with-lease` |
| `gca` / `gcam` / `gplr` | amend 上次提交 / 暂存全部后 amend / rebase + autostash pull |
| `dprune` | `docker system prune -af --volumes` |

以上函数在非 TTY 环境一律拒绝；需要自动化时请直接调用底层命令并自行确认风险。

## 键位速查

| 键位 | 功能 | 来源 |
|---|---|---|
| `Ctrl+A` / `Ctrl+E` | 行首 / 行尾（⌘← / ⌘→ 被终端映射成 ^A/^E 时同样生效） | `core.zsh` 的 `bindkey -e` |
| `Tab` | 补全菜单（底部搜索框 + 预览） | fzf-tab |
| `Ctrl+P` / `Ctrl+N` / `↑` / `↓` | 历史前缀搜索（上下键一致按已输入前缀过滤） | core.zsh |
| `Home` / `End` / `Delete` | 行首 / 行尾 / 删除字符（terminfo 绑定） | core.zsh |
| `Ctrl+R` | 交互式历史搜索 | Television |
| `Ctrl+T` | 智能路径补全 | Television |
| `Alt+C` | zoxide 目录跳转（fzf 选择） | tools.zsh |
| `Alt+1` ~ `Alt+9` | **跳到目录栈第 N 项**（同 `dirs -v` 编号，0 为当前目录） | core.zsh |
| `Ctrl+X Ctrl+E` | 用 `$VISUAL`/`$EDITOR` 编辑当前命令行 | 原生 `edit-command-line` |
| `Ctrl+X Ctrl+F` | 用 Television 选文件并打开 | core.zsh |
| `Ctrl+X Ctrl+R` | 重载 zsh 配置 | core.zsh |
| `Ctrl+X Ctrl+C` / `Ctrl+X Ctrl+V` | 复制 / 粘贴当前命令 | core.zsh |
| `Ctrl+X Ctrl+X` | 交换光标与标记 | core.zsh |
| `Ctrl+G` | lazygit | tools.zsh |
| `Ctrl+Z` | zellij 会话管理 | tools.zsh |
| `Alt+Enter` | 在新行执行当前命令（保留当前行） | core.zsh |
| `Alt+.` | 插入上一命令最后一个参数 | core.zsh |
| `Alt+B` / `Alt+F` | 单词后退 / 前进 | core.zsh |

> `Ctrl+Z` 已被 zellij 接管，会失去「挂起前台任务」的原义。
> `Ctrl+G` 同样是自定义 widget（emacs 模式下原义为 `send-break`，中断当前行）。

## 插件一览

全部由 zinit 管理（`lib/plugins.zsh`），**全部 `ver` pin 到已验证 commit**。视觉类插件用 `wait'0'` Turbo 延迟加载（首提示符前就绪，
不占启动耗时）；`zsh-abbr` 保持同步，使缩写对交互式 shell 立即可用。

| 插件 | 加载 | 作用 | 你该怎么用 |
|---|---|---|---|
| fzf-tab | Turbo | 补全菜单增强 | 按 `Tab` 后：`/` 连续触发、`,`/`.` 切换分组、方向键选择 |
| zsh-autosuggestions | Turbo | 灰色行内历史建议 | 输入时灰色字是建议，按 `→`（End）采纳 |
| fast-syntax-highlighting | Turbo | 命令行实时语法高亮 | 无需操作：命令合法显绿、非法显红 |
| zsh-you-should-use | Turbo（`ver` pin commit） | 提醒你有更短的缩写可用 | 手敲完整命令执行后提示「abbr … → gs」；用缩写本身不提醒（`lib/ysu-abbr.zsh` 追踪 `abbr-expand-line` 展开的键防自指，并跳过 1 字符缩写如 `g→git` 降噪） |
| zsh-abbr | 同步（`ver` pin commit） | 缩写展开引擎 | 输入缩写 + `空格` 展开为完整命令；新增缩写改 `lib/abbr.zsh`；`ABBR_USER_ABBREVIATIONS_FILE` 指向只读空普通文件 `abbr-empty-user`，彻底禁用 `abbr add` 持久化写入 |

补全引擎 **carapace** 与提示符 **starship** 都不是 zinit 插件，由 Homebrew 提供。
carapace 在 `lib/completion.zsh` 的 `compinit` 之后经缓存初始化，统一接管主流命令补全（fzf-tab 为其菜单与预览做增强）；
`cd`、`abbr` 等少数内部命令保留原生补全，Homebrew 自带的少量补全文件（如 `yazi`/`yq`）留在 fpath 中。
starship 的初始化在 `.zshrc` 末尾（`_zsh_cached_init` 缓存）。

升级锁定版本的组件：`zinit` 改 `install.sh` 顶部 `ZINIT_VERSION` 后重跑 `./install.sh`；
插件改 `lib/plugins.zsh` 中对应的 `ver'<commit>'` 与 `_ZSH_PLUGIN_PINS` 后重开 shell 并执行 `mise run test` 验证。
`up` 不更新任何 zinit 插件，避免未经验证的上游改动进入工作环境。
注意不要在 `~/.local/share/zinit/plugins/` 目录下批量运行 Markdown 格式化工具（如 `rumdl --fix`），会弄脏插件工作区导致 `git pull` 失败。

## 环境变量来源

| 变量 | 设置位置 | 值 / 说明 |
|---|---|---|
| `XDG_*` / `ZDOTDIR` | `.zshenv` | `~/.config`、`~/.local/share`、`~/.local/state`、`~/.cache`、`$XDG_CONFIG_HOME/zsh` |
| `ZSH_CONF_DIR` | `.zshenv` | 由 `.zshenv` 真实路径解析出的仓库目录（`/Users/.../.config/zsh`），内部 `source` 均以此定位，不受临时 `ZDOTDIR` 影响 |
| `STARSHIP_CONFIG` | `.zshenv` | 指向 `$ZSH_CONF_DIR/starship.toml`；家目录无需额外软链 |
| `EDITOR` / `VISUAL` / `SUDO_EDITOR` | `.zshenv` | 尊重预设值；否则按 `nvim → vim → vi` 回退 |
| `LANG` / `BROWSER` | `.zshenv` | `en_US.UTF-8` / `open` |
| `LESS` / `PAGER` / `MANPAGER` / `MOOR` / `BAT_PAGER` | `.zshenv` | less 兜底参数；分页器按 `moor → less` 回退，moor 选项为一屏直出、退出不清屏 |
| `PATH` | `.zshenv` | 保序清洗：空 PATH 按 seed 顺序兜底；非空时继承与 `local.zsh` 的条目保持原顺序（过滤非绝对/不存在目录与 polaris），再把缺失的基础/系统目录追加到末尾 → `typeset -gU` 去重；`local.zsh` 需优先的目录用前置写法 |
| `fpath` | `.zshenv` | 前置 `/opt/homebrew/share/zsh/site-functions`；`typeset -gU` 去重 |
| `HOMEBREW_NO_*` / `MISE_YES` | `.zshenv` | 关闭自动更新、交互询问、环境提示 |
| `NODE_REPL_HISTORY` `NPM_CONFIG_USERCONFIG` `LESSHISTFILE` `DOCKER_CONFIG` | `.zshenv` | 各工具的 XDG 落点 |
| 本机私有变量 / PATH | `local.zsh`（不入库） | 由 `.zshenv` 加载，脚本与子进程同样可见 |

> `.zshenv` 的 `_zsh_path_reset` 在 PATH 为空时按 seed 顺序兜底（`~/.local/bin`、mise shims、Homebrew、系统目录），
> 非空时保留继承顺序并把缺失目录追加到末尾：继承的 PATH 为空时（`env -i`、cron、launchd 最小环境）
> 不会出现 `sort`/`grep` 等基础命令 `command not found`，同时不会让补齐目录反超已有的 `/opt/homebrew/bin`。

## 常见排障

| 现象 | 原因 | 处理 |
|---|---|---|
| 缩写敲了没反应（如 `ls`/`cat`） | abbr 文件未加载 | 确认 `lib/plugins.zsh` 与 `lib/abbr.zsh` 已加载；smoke 会断言 |
| `Ctrl+T` / `Ctrl+R` 无反应 | Television 初始化失败 | 检查 `tv init zsh` 与 init 缓存 |
| `vf` 无反应 | 非 TTY 下 Television 无法交互 | 在真终端运行（注意：`vf` 是函数；abbr 里已改名 `vfn`） |
| 提示符退回默认 | starship 未初始化 | `command -v starship`；检查 `.zshenv` 的 `STARSHIP_CONFIG` 与 `.zshrc` 末尾初始化 |
| `y <查询>` 没打开预期目录 | zoxide 查询无结果（查询参数须不是已存在目录） | 用 `zoxide query -- <查询>` 验证 |
| `y` 退出后目录没变化 | 旧 shell 未重载函数定义 | 执行 `exec zsh` 重载（新版 `y` 通过 `--cwd-file` 跟随 yazi 目录） |
| `uv`/`kubectl` 等无补全 | carapace 未初始化 | 确认 `lib/completion.zsh` 的 carapace 段已加载、`~/.cache/zsh/init/carapace.zsh` 存在；smoke 会断言 |
| 历史命令莫名丢失 | 历史去重选项与 `SHARE_HISTORY` 冲突 | 使用 `HIST_SAVE_NO_DUPS`（写盘去重、不删旧条目）；smoke 会断言 |
| 系统命令找不到 | 继承 PATH 为空 | `.zshenv` 提供系统目录兜底 |
| 非交互脚本里找不到 `TAVILY_API_KEY` | 密钥刻意只在交互 shell 加载 | 将密钥写入 `~/.config/zsh-secrets/secrets.zsh` 后在交互 shell 中运行，或由脚本自行 source |
| 交互 `JAVA_HOME` / `.mise.toml` 环境未生效 | 缓存过期或项目配置未信任 | 用 `mise trust` 信任项目配置；删 `~/.cache/zsh/init/mise_activate.zsh` 后重开 shell |
| 启动慢 | 插件/补全/init 缓存异常 | 用 `ZSH_PROFILE=1 zsh -i -c zprof` 定位；正常约 0.09–0.11s（缓存已预热时） |
| NoLive 未隐藏 Live Activities | LaunchAgent 未启动或受限权限未授予 | `nolive status` 检查；依次执行 `nolive install`、`nolive grant`；`brew bundle` 报未信任 tap 时先 `brew trust syscl/tap` |
| 改了配置没生效 | 改了 `~/` 下的同名文件 | zsh 只读 `$ZDOTDIR` 下的版本；家目录只有 `~/.zshenv` 软链 |
| ⌘← 插入一个 `^A`，跳不到行首 | `EDITOR=nvim` 让 zsh 把 `main` 键位切成 vi 风格，`^A` 变成 self-insert | `core.zsh` 开头的 `bindkey -e` 未生效；用 `bindkey -M main "^A"` 验证应为 `beginning-of-line` |
| lint 报错 | shuck 配置或代码问题 | `mise run lint`；ShellCheck 不支持 Zsh |
