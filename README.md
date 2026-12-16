# Zsh 配置

一套可安装的 Zsh 配置：zinit 管理插件与补全，Brewfile 声明命令行工具，mise 管理门禁工具。配置集中在 `~/.config/zsh`，由 `~/.zshenv`（软链）接管 `ZDOTDIR` 后加载。

## 架构：两个入口文件

这是本配置最重要的设计决定 —— **没有 `.zprofile`**。

```text
~/.zshenv  → 软链到 ~/.config/zsh/.zshenv     唯一必需的家目录入口

~/.config/zsh/
├── .zshenv        所有 zsh 进程（含脚本、子进程）读取
│                  XDG / ZDOTDIR / PATH / fpath / EDITOR / 工具 XDG 落点 / local.zsh
│                  硬约束：零外部命令、零输出、幂等
├── .zshrc         仅交互式 shell 读取
│                  zinit → hooks → core → completion
│                  → plugins → tools → functions → starship
├── starship.toml  提示符配置（~/.config/starship.toml 软链到此，仓库为唯一来源）
└── lib/
    ├── core.zsh        核心选项、历史、目录栈、通用键位与基础 widget
    ├── completion.zsh  补全系统（carapace、fzf-tab、zicompinit）
    ├── plugins.zsh     zinit 插件（当前同步加载，见文件内注释）
    ├── abbr.zsh        全部可展开缩写（唯一来源）
    ├── hooks.zsh       mise activate / direnv hook（外部命令，仅交互）
    ├── ysu-abbr.zsh    YSU wrapper（让 YSU 检测 zsh-abbr 缩写）
    └── tools.zsh       zoxide / tv / lazygit / zellij 集成
```

### 为什么不用 `.zprofile`

登录环境（PATH、fpath、EDITOR、密钥）如果放在 `.zprofile`，**只有登录 shell 能读到**。
IDE 集成终端、子 shell、脚本全部会丢失这些变量 —— 而 `fpath` 不会被导出，
连登录 shell 派生的子 shell 都会丢掉 Homebrew 补全目录与 mise 的 `chpwd` hook。

把这些幂等、无外部命令的设置全部放进 `.zshenv` 后，**登录与非登录 shell 行为完全一致**，
这类缺陷从架构上消失。实测启动耗时也随之趋同（登录/非登录基本一致；当前约 0.12–0.13s，见下文「启动优化」）。

需要外部命令的 `mise activate` 与 `direnv hook` 不能放 `.zshenv`（脚本每次启动都要读），
放进 `lib/hooks.zsh`，由 `.zshrc` 注册的一次性 `precmd` 钩子在首个 prompt 后加载。
mise shims 已由 `.zshenv` 放进 PATH，所以脚本不依赖 hook 也能用到 mise 管理的运行时。

> **NO_GLOBAL_RCS 的副作用**：`.zshenv` 用 `setopt NO_GLOBAL_RCS` 阻止 macOS 的 `/etc/zprofile` 重排 PATH，
> 但这也跳过了 `/etc/zshrc` 与 `/etc/zshrc_Apple_Terminal`。
> `lib/core.zsh` 已补回 `disable log`（否则 zsh 内建 `log` 会遮蔽 `/usr/bin/log`）、
> `COMBINING_CHARS` 以及 terminfo 的 Home/End 绑定；
> `.zshrc` 在 `TERM_PROGRAM` 有对应系统文件时会主动 `source /etc/zshrc_$TERM_PROGRAM`
> （macOS 下即 Apple Terminal 的 OSC 7 / 会话恢复集成）。

## 启动链路

```text
所有 zsh 进程：  .zshenv
交互式 shell：   .zshenv → .zshrc
                    ├─ zinit 引导
                    ├─ lib/hooks.zsh（首个 prompt 后一次性加载：mise + direnv）
                    ├─ lib/core.zsh → completion.zsh
                    ├─ lib/plugins.zsh（同步加载，避免 Turbo 的 cwd 闪烁）
                    ├─ lib/tools.zsh（各节按命令存在性守卫）
                    ├─ functions.zsh
                    └─ starship 初始化（eval "$(starship init zsh --print-full-init)"）
```

## 缩写与函数的归属约定

| 类型 | 位置 | 判据 |
|---|---|---|
| 可展开缩写 | `lib/abbr.zsh` | 单行、无参数校验、无条件分支（含管道/&& 无妨） |
| 函数 | `functions.zsh` | 需要参数校验、循环、交互确认、case 分支、多行逻辑 |

**不要在 `functions.zsh` 里定义 alias。** 同一个词同时存在 abbr 与 alias 时，
交互式走 abbr 展开、脚本走 alias 展开，会造成静默的语义分叉。

> **关键机制**：`zsh-abbr` v6 的 `_abbr:util_check_command` 会**静默拒绝**与已存在命令
> 同名的缩写（`ls`/`cat`/`grep`/`find`/`diff`/`du`/`top`/`ps`/`fd`/`cc`/`vi`/`vim` 等）。
> `lib/abbr.zsh` 优先直接写入 zsh-abbr 的 session 字典（避开 v6.5 每次 `abbr -S` 触发
> job-queue pop 的启动开销）；若该内部变量不可用，则回退到 `abbr -S`，
> 此时依赖 `lib/plugins.zsh` 在加载期间临时置 `ABBR_FORCE=1`，加载完立即复位。
> 这样配置文件里的缩写全部生效，而你手动执行 `abbr` 时仍能收到冲突警告。

## 日常用法

| 命令 | 作用 |
|---|---|
| `reload`（abbr） | `exec zsh`，重载配置 |
| `take <目录>...` | 创建全部目录并进入最后一级 |
| `y [目录或查询]` | yazi；查询参数先走 zoxide，不改父 shell 目录 |
| `vf` | 用 Television 选文件，Neovim 打开 |
| `vfn` | 直接打开 `functions.zsh`（abbr） |
| `vz` | 用 nvim 打开 `.zshrc`（abbr） |
| `bak <file>` | 时间戳备份，冲突时追加序号 |
| `ginit` | 无 `.gitignore` 时从模板生成，然后 `git init` + 首次提交 |
| `gnew <分支名>` | 新建分支并推送 |
| `gacp [msg]` | add all + commit + push |
| `gfix` | 修复上次提交并强推 |
| `gprune-local` | 删除已合并的本地分支 |
| `up` | 依次更新 Homebrew、mise、uv、zinit、tldr；单步失败不中断 |
| `psk <pattern>` | `pgrep -f` 匹配并结束进程，真终端下先确认 |
| `pk <端口>` | 杀掉占用指定端口的进程 |
| `extract` / `compress` | 解压 / 压缩 |
| `zshdiag`（abbr） | 输出 zinit report 与状态 |
| `meminfo` / `diskinfo` | 内存 / 磁盘信息 |

Git 缩写（`g`/`gs`/`gss`/`gco`/`gpl`/`gps` 等）、`ls`/`cat` 的默认参数，以及
`d`/`dc`/`zj`/`mi`/`uv*` 等同类命令缩写全部在 `lib/abbr.zsh`。
**不遮蔽** CLI 参数不兼容的系统命令：`rg`/`fd`/`dust`/`delta`/`procs`/`btop` 直接使用即可
（否则 `grep -rn` 会变成 `rg -r n` 静默替换文本，`find -name`/`du -sh`/`diff -u` 会报错）。

### 提示符

极简一行：`…/app  main  ➜`，只有目录、分支、指针；配置在本仓库 `starship.toml`
（`~/.config/starship.toml` 是软链，仓库是唯一来源）。

颜色目前用 `#rrggbb`：不认 24-bit 的终端会把 `38;2;r;g;b` 里的 `r` 当 256 色索引，
整行会变成同一个颜色；遇到这种情况把 style 换成 16 色名字（`blue`/`green`/`bright-black`）。

**启动优化**：zoxide / tv / starship 的 init 输出缓存在 `~/.cache/zsh/init/`
（按二进制 mtime 失效，升级后自动重建）；`compinit` 用 `-C` 跳过 compaudit 的目录权限审计。

当前实测交互启动约 **0.12–0.13s**（随机器负载略有波动）。`lib/abbr.zsh` 的上百个缩写
最初逐个调用 `abbr -S` 会占约 0.2s（zsh-abbr v6.5 的 session scope 仍会触发 job-queue pop）；
现在改为直接写入 session 字典（保留 `abbr -S` 回退路径），启动已降至与无 abbr 时相当。

需要定位启动耗时可用：`ZSH_PROFILE=1 zsh -i -c zprof`。

## 安装

只支持 **Apple Silicon macOS + Homebrew**。

```sh
git clone <repo> ~/.config/zsh
~/.config/zsh/install.sh            # 默认快速档
~/.config/zsh/install.sh --full     # 先跑 shuck，再跑完整 smoke
~/.config/zsh/install.sh --dry-run  # 只打印动作，不写盘，不要求已装 Homebrew
```

脚本会软链 `~/.zshenv` 与 `~/.zshrc`（以及 `~/.config/starship.toml`）、创建 `local.zsh`、
安装 Brewfile 工具与 mise 工具、获取 zinit 并预热插件缓存，最后验证 `ZDOTDIR` 交接并跑 smoke。

> `mise.toml` 只声明仓库自己需要的 `shuck`；node/python/go/java 等运行时版本由全局
> `~/.config/mise/config.toml` 管理，`install.sh` 不再顺带安装整套运行环境。

> 脚本**不对核心配置做 `zcompile`**。实测：zsh 在 `source` 某文件时，只要同名源文件存在
> 就一定读源文件，不会因 `.zwc` 更新而改用 `.zwc`；删掉源文件后 `source` 直接报错。
> 因此对 `.zshenv`/`.zshrc`/`lib/*.zsh` 做 zcompile 产生的 `.zwc` 完全无效，
> 只会制造「改了没生效」的误判风险。

## 本地设置

`local.zsh` 由 `.zshenv` 加载 —— **每个 zsh 进程（含脚本、子进程）都能读到**，
所以密钥对脚本同样可用。该文件已被 `.gitignore` 排除，模板见 `local.zsh.example`。

硬约束：`local.zsh` **不得产生任何输出**（会破坏管道语义与提示符渲染），
**不得调用外部命令**（`.zshenv` 每个进程都读，fork 会拖慢脚本）。

## 测试

```zsh
mise run lint    # shuck check（唯一 lint；ShellCheck 不支持 Zsh）
mise run test    # ZDOTDIR=$PWD zsh test/smoke.zsh
mise run fmt     # shfmt -d .（只报告，不改写）
```

smoke 测试覆盖：文件与语法完整性、**三种 shell 的 PATH/fpath/EDITOR 一致性**、
mise hook 恰好注册一次、zoxide 只初始化一次、`Alt+1` 目录栈绑定、
**与系统命令同名的缩写必须生效**（防 `ABBR_FORCE` 回归）、abbr 展开结果、
`NO_GLOBAL_RCS` 下 `log` 不被内建遮蔽、`zinit` 缺失时的降级启动、交互启动无 stderr 输出，
以及 `meminfo`/`bak`/`take`/`compress`/`extract`/`ginit` 的行为回归。
工具缺失一般只 WARN 不 FAIL —— 配置中的缩写与 smoke 的交互状态断言都已按工具存在性条件加载。

## 缩写与命令替代速查

### 参数默认缩写（仅在对应工具存在时定义）

| 原命令 | 替代 | 工具 |
|---|---|---|
| `ls` `ll` `la` `l` `lt` `tree` `lta` | 常用参数版 | eza |
| `cat` `catn` `bhead` `btail` | `bat` 各风格 | bat |
| `fd` | `fd --hidden --follow --exclude .git` | fd |
| `get` `post` `put` `patch` `delete` | `xh GET` 等方法缩写 | xh |
| `lg` / `lzd` | `lazygit` / `lazydocker` | 对应工具 |
| `d` `dc` `dps` `dpsa` `dlog` `dexec` `dprune` `dimg` | docker 系列 | docker |
| `zj` `zja` `zjr` `zjs` `zjd` | zellij 系列 | zellij |
| `mi` `mil` `miu` `mii` `mir` `mie` | mise 系列 | mise |
| `uvs` `uvr` `uva` `uvrm` `uvi` `uvt` `uvtl` `uvtr` | uv 系列 | uv |

### Git 缩写

`g` `ga` `gaa` `gap` `gc` `gcm` `gca` `gcam` `gco` `gcb` `gs` `gss`
`gpl` `gplr` `gps` `gpsf` `gpsu` `gl` `glg` `glga` `gd` `gds` `gdt` `gbr` `gbrd` `gbrD`
`grh` `grs` `grm` `gsta` `gstaa` `gstl` `gstp` `gstd` `gclean` `gprune` `gfetch` `gsync`

> `gs` 是 `git status --short --branch`；完整版用 `gss`。

## 键位速查

| 键位 | 功能 | 来源 |
|---|---|---|
| `Ctrl+A` / `Ctrl+E` | 行首 / 行尾（⌘← / ⌘→ 被终端映射成 ^A/^E 时同样生效） | `core.zsh` 的 `bindkey -e` |
| `Tab` | 补全菜单（底部搜索框 + 预览） | fzf-tab |
| `Ctrl+P` / `Ctrl+N` | 历史前缀搜索 | core.zsh |
| `Ctrl+R` | 交互式历史搜索 | Television |
| `Ctrl+T` | 智能路径补全 | Television |
| `Alt+C` | zoxide 目录跳转（fzf 选择） | tools.zsh |
| `Alt+1` ~ `Alt+9` | **跳到目录栈第 N 项** | core.zsh |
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
> `Ctrl+G` 同样是自定义 widget（原义为 bell）。

## 插件一览

全部由 zinit 管理（`lib/plugins.zsh`）；当前**同步加载**（原因：Turbo 在首提示符后 `cd` 到插件目录，
macOS Terminal 会把这个瞬时 cwd 显示在标签标题上）。

| 插件 | 作用 | 你该怎么用 |
|---|---|---|
| fzf-tab | 补全菜单增强 | 按 `Tab` 后：`/` 连续触发、`,`/`.` 切换分组、方向键选择 |
| zsh-autosuggestions | 灰色行内历史建议 | 输入时灰色字是建议，按 `→`（End）采纳 |
| fast-syntax-highlighting | 命令行实时语法高亮 | 无需操作：命令合法显绿、非法显红 |
| zsh-you-should-use | 提醒你有更短的缩写可用 | 手敲完整命令执行后提示「abbr … → gs」；用缩写本身不提醒（`lib/ysu-abbr.zsh` 会追踪 abbr 展开来源，避免自指） |
| zsh-abbr | 缩写展开引擎 | 输入缩写 + `空格` 展开为完整命令；新增缩写改 `lib/abbr.zsh` |

补全引擎 **carapace** 与提示符 **starship** 都不是 zinit 插件，由 Homebrew 提供；
starship 的初始化在 `.zshrc` 末尾（`eval "$(starship init zsh --print-full-init)"`），无需管理。

## 环境变量来源

| 变量 | 设置位置 | 值 / 说明 |
|---|---|---|
| `XDG_*` / `ZDOTDIR` | `.zshenv` | `~/.config`、`~/.local/share`、`~/.local/state`、`~/.cache`、`$XDG_CONFIG_HOME/zsh` |
| `EDITOR` / `VISUAL` / `SUDO_EDITOR` | `.zshenv` | 默认 `nvim`，尊重预设值 |
| `LANG` / `LESS` / `BROWSER` | `.zshenv` | `en_US.UTF-8` / 分页参数 / `open` |
| `PATH` | `.zshenv` | 个人与工具目录前置 → 继承值 → 系统目录兜底；`typeset -gU` 去重 |
| `fpath` | `.zshenv` | 前置 `/opt/homebrew/share/zsh/site-functions`；`typeset -gU` 去重 |
| `HOMEBREW_NO_*` / `MISE_YES` | `.zshenv` | 关闭自动更新、交互询问、环境提示 |
| `NODE_REPL_HISTORY` `NPM_CONFIG_USERCONFIG` `LESSHISTFILE` `DOCKER_CONFIG` | `.zshenv` | 各工具的 XDG 落点 |
| 本机密钥 / 私有 PATH | `local.zsh`（不入库） | 由 `.zshenv` 加载，脚本与子进程同样可见 |

> `.zshenv` 末尾追加 `/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin` 作为兜底：
> 继承的 PATH 为空时（`env -i`、cron、launchd 最小环境）不补齐会出现
> `sort`/`grep` 等基础命令全部 `command not found`。

## 常见排障

| 现象 | 原因 | 处理 |
|---|---|---|
| 缩写敲了没反应（如 `ls`/`cat`） | `zsh-abbr` 默认拒绝与已存在命令同名的缩写；或 abbr 文件未加载 | 确认 `lib/abbr.zsh` 已加载；若走 `abbr -S` 回退路径，检查 `lib/plugins.zsh` 的 `ABBR_FORCE=1`；smoke 会断言 |
| `Ctrl+T` / `Ctrl+R` 无反应 | Television 未装或初始化失败 | `brew list television`；检查 `tv init zsh` |
| `vf` 无反应 | 非 TTY 下 Television 无法交互 | 在真终端运行（注意：`vf` 是函数；abbr 里已改名 `vfn`） |
| 提示符退回默认 | starship 未初始化 | `command -v starship`；检查 `~/.config/starship.toml` 软链与 `.zshrc` 第 8 节 |
| `y <查询>` 不开目录 | zoxide 未装或查询无结果 | `command -v zoxide`、`zoxide query -- <查询>` |
| 系统命令找不到 | 继承 PATH 为空 | `.zshenv` 已有系统目录兜底 |
| 本机环境变量未生效 | 写错文件 | 只写 `local.zsh`，由 `.zshenv` 加载，重开任意 shell |
| 启动慢 | 插件/补全/init 缓存或 abbr 定义回退到 `abbr -S` | 用 `zprof` 定位；当前正常约 0.12–0.13s；升级 zsh-abbr 后若缩写失效，检查 `lib/abbr.zsh` 的直接字典路径并回退 |
| 改了配置没生效 | 改了 `~/` 下的同名文件 | zsh 只读 `$ZDOTDIR` 下的版本；家目录入口是软链 |
| ⌘← 插入一个 `^A`，跳不到行首 | `EDITOR=nvim` 让 zsh 把 `main` 键位切成 vi 风格，`^A` 变成 self-insert | `core.zsh` 开头的 `bindkey -e` 未生效；用 `bindkey -M main "^A"` 验证应为 `beginning-of-line` |
| lint 报错 | shuck 配置或代码问题 | `mise run lint`；ShellCheck 不支持 Zsh |
