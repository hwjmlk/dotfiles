# Zsh 配置速查表

只做速查；背景与决策见 [README.md](README.md)。

## 文件职责

| 文件 | 职责 |
|---|---|
| `~/.zshenv` | 软链到仓库 `.zshenv`，负责把 `ZDOTDIR` 指向本仓库 |
| `.zshenv` | 所有 zsh 进程：XDG、`ZDOTDIR`、PATH、fpath、EDITOR、工具 XDG 落点、`local.zsh` |
| `.zshrc` | 仅交互：instant prompt → hooks → zinit → 补全 → 键位 → Turbo → functions → p10k |
| `.p10k.zsh` | 提示符外观（生成物，改后新开 shell 生效） |
| `functions.zsh` | 全部个人函数（**不含任何 alias**） |
| `lib/abbr.zsh` | 全部可展开缩写（**唯一来源**） |
| `lib/hooks.zsh` | `mise activate` + `direnv hook`（外部命令，仅交互） |
| `lib/core.zsh` | 选项、历史、目录栈、基础键位 |
| `lib/completion.zsh` | 补全初始化（carapace、fzf-tab、zicompinit） |
| `lib/keybindings.zsh` | 键位与 widget |
| `lib/plugins.zsh` | zinit Turbo 插件 |
| `lib/prompt.zsh` | p10k instant prompt + 插件前置变量 |
| `lib/tools/*.zsh` | zoxide / tv / lazygit / zellij 集成 |
| `local.zsh` | 本机环境变量与密钥，**不入库**，由 `.zshenv` 加载（模板 `local.zsh.example`） |
| `gitignore.template` | `ginit` 复制的 Git Ignore 模板 |
| `Brewfile` / `mise.toml` | Homebrew 工具 / shuck（`latest`）声明 |

**没有 `.zprofile`** —— 登录环境全部并入 `.zshenv`，登录与非登录 shell 行为一致。

## 缩写与函数

可展开缩写（118 条）全部在 `lib/abbr.zsh`；函数（17 个）全部在 `functions.zsh`。

| 命令 | 作用 |
|---|---|
| `reload` | `exec zsh -l` |
| `c` / `..` / `...` / `....` / `.....` | `clear` / 上 1~4 级 |
| `ds` | `dirs -v`（目录栈） |
| `take <目录>...` | 建全部目录并进入最后一级 |
| `y [目录或查询]` | yazi；查询参数先走 zoxide，不改父 shell 目录 |
| `vf` | Television 选文件，Neovim 打开 |
| `bak <file>` | 时间戳备份，冲突加序号 |
| `psk <pattern>` | `pgrep -f` 匹配并结束进程，真终端先确认（`PSK_YES=1` 跳过） |
| `pk <端口>` | 杀掉占用端口的进程 |
| `extract` / `compress` | 解压 / 压缩 |
| `ginit` / `gnew` / `gacp` / `gfix` / `gprune-local` | Git 工作流函数 |
| `up` | Homebrew → mise(`prune`) → uv → zinit → tldr；失败续跑，最终非零 |
| `zshdiag` | `zinit report` + `zinit zstatus` |
| `meminfo` / `diskinfo` / `cpuinfo` / `sysinfo` | 系统信息 |
| `zshrc` | 用 `$EDITOR` 打开 `.zshrc` |

Git 缩写：`g` `ga` `gaa` `gap` `gc` `gcm` `gca` `gcam` `gco` `gcb` `gs` `gst` `gss`
`gpl` `gplr` `gps` `gpsf` `gpsu` `gl` `glg` `glga` `gd` `gds` `gdt` `gbr` `gbrd` `gbrD`
`grh` `grs` `grm` `gsta` `gstaa` `gstl` `gstp` `gstd` `gclean` `gprune` `gfetch` `gsync`

> `gs` 与 `gst` 都是 `git status --short --branch`；完整版用 `gss`。
> 历史上 `gst` 在 abbr 与 alias 里指向不同命令，已统一。

## 命令替代（仅在对应工具存在时定义）

| 原命令 | 替代 | 工具 |
|---|---|---|
| `ls` `ll` `la` `l` `lt` `tree` `lta` | 常用参数版 | eza |
| `cat` `catn` `bhead` `btail` | `bat` 各风格 | bat |
| `grep` | `rg --hidden --follow --glob "!.git"` | ripgrep |
| `find` / `fd` | `fd` / `fd --hidden --follow --exclude .git` | fd |
| `diff` | `delta` | delta |
| `du` | `dust` | dust |
| `top` | `btop` | btop |
| `ps` | `procs` | procs |
| `lg` / `lzd` | `lazygit` / `lazydocker` | 对应工具 |
| `d` `dc` `dps` `dpsa` `dlog` `dexec` `dprune` `dimg` | docker 系列 | docker |
| `zj` `zja` `zjr` `zjs` `zjd` | zellij 系列 | zellij |
| `mi` `mil` `miu` `mii` `mir` `mie` | mise 系列 | mise |
| `uvs` `uvr` `uva` `uvrm` `uvi` `uvt` `uvtl` `uvtr` | uv 系列 | uv |

## 键位

| 键位 | 功能 | 来源 |
|---|---|---|
| `Tab` | 补全菜单（底部搜索框 + 预览） | fzf-tab |
| `Ctrl+P` / `Ctrl+N` | 历史前缀搜索 | keybindings.zsh |
| `Ctrl+R` | 交互式历史搜索 | Television |
| `Ctrl+T` | 智能路径补全 | Television |
| `Alt+C` | zoxide 目录跳转（fzf 选择） | tools/zoxide.zsh |
| `Alt+1` ~ `Alt+9` | **跳到目录栈第 N 项** | core.zsh |
| `Ctrl+X Ctrl+E` | 用 `$VISUAL`/`$EDITOR` 编辑当前命令行 | 原生 `edit-command-line` |
| `Ctrl+X Ctrl+F` | 用 Television 选文件并打开 | keybindings.zsh |
| `Ctrl+X Ctrl+R` | 重载 zsh 配置 | keybindings.zsh |
| `Ctrl+X Ctrl+C` / `Ctrl+X Ctrl+V` | 复制 / 粘贴当前命令 | keybindings.zsh |
| `Ctrl+X Ctrl+X` | 交换光标与标记 | core.zsh |
| `Ctrl+G` | lazygit | tools/lazygit.zsh |
| `Ctrl+Z` | zellij 会话管理 | tools/zellij.zsh |
| `Alt+Enter` | 在新行执行当前命令（保留当前行） | keybindings.zsh |
| `Alt+.` | 插入上一命令最后一个参数 | core.zsh |
| `Alt+B` / `Alt+F` | 单词后退 / 前进 | core.zsh |

> `Ctrl+Z` 已被 zellij 接管，会失去「挂起前台任务」的原义。
> `Ctrl+G` 同样是自定义 widget（原义为 bell）。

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
> 注意：`mise activate` 在「继承 PATH 为空」的极端场景下仍会截断 PATH，
> 真实终端（总是继承 PATH）不受影响。

## 测试速查

| 命令 | 用途 |
|---|---|
| `mise run lint` | `shuck check`（唯一 lint） |
| `mise run test` | `ZDOTDIR=$PWD zsh test/smoke.zsh` |
| `mise run fmt` | `shfmt -d .`（只报告，不改写） |

| 基线 | 当前值 |
|---|---|
| smoke | 31 passed / 0 failed / 0 warn |
| 启动耗时（继承 PATH，中位） | 登录 216ms / 非登录 211ms |

## 常见排障

| 现象 | 原因 | 处理 |
|---|---|---|
| 缩写敲了没反应（如 `ls`/`cat`/`grep`） | `zsh-abbr` 默认拒绝与已存在命令同名的缩写 | 确认 `lib/plugins.zsh` 的 `atload` 里有 `ABBR_FORCE=1`；smoke 会断言此项 |
| `Ctrl+T` / `Ctrl+R` 无反应 | Television 未装或初始化失败 | `brew list television`；检查 `tv init zsh` |
| `vf` 无反应 | 非 TTY 下 Television 无法交互 | 在真终端运行 |
| 提示符退回默认 | `.p10k.zsh` 未加载 | 检查 `ZDOTDIR` 与 `.zshrc` 末尾 source |
| `y <查询>` 不开目录 | zoxide 未装或查询无结果 | `command -v zoxide`、`zoxide query -- <查询>` |
| 系统命令找不到 | 继承 PATH 为空 | `.zshenv` 已有系统目录兜底；检查是否被 `mise activate` 截断 |
| 本机环境变量未生效 | 写错文件 | 只写 `local.zsh`，由 `.zshenv` 加载，重开任意 shell |
| 启动慢 | 同步插件增多 | 确认 `zinit ice` 都带 `wait`；`zsh-abbr` 同步加载会占 250ms |
| 改了配置没生效 | 改了 `~/` 下的同名文件 | zsh 只读 `$ZDOTDIR` 下的版本；家目录入口是软链 |
| lint 报错 | shuck 配置或代码问题 | `mise run lint`；ShellCheck 不支持 Zsh |

## 安装速查

| 步骤 | 命令 / 说明 |
|---|---|
| 克隆 | `git clone <repo> ~/.config/zsh` |
| 安装（快速档） | `~/.config/zsh/install.sh` |
| 安装（完整验收） | `~/.config/zsh/install.sh --full`：shuck + 完整 smoke |
| 排练 | `~/.config/zsh/install.sh --dry-run`：只打印，不写盘，不要求已装 Homebrew |
| 平台 | 仅 Apple Silicon macOS + Homebrew |
| Brewfile 名称差异 | `television`→`tv`、`ripgrep`→`rg`、`neovim`→`nvim`、`tlrc`→`tldr`（按二进制名查安装状态） |
