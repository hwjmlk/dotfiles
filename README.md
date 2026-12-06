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
│                  instant prompt → hooks → zinit → core → completion
│                  → keybindings → plugins → tools → functions → p10k
└── lib/
    ├── core.zsh        选项、历史、目录栈、基础键位
    ├── completion.zsh  补全系统（carapace、fzf-tab、zicompinit）
    ├── keybindings.zsh 键位与 widget
    ├── plugins.zsh     zinit Turbo 插件
    ├── abbr.zsh        全部可展开缩写（唯一来源）
    ├── hooks.zsh       mise activate / direnv hook（外部命令，仅交互）
    ├── prompt.zsh      p10k instant prompt + 插件前置变量
    ├── functions.zsh   全部个人函数（不含任何 alias）
    └── tools/          zoxide / tv / lazygit / zellij 集成
```

### 为什么不用 `.zprofile`

登录环境（PATH、fpath、EDITOR、密钥）如果放在 `.zprofile`，**只有登录 shell 能读到**。
IDE 集成终端、子 shell、脚本全部会丢失这些变量 —— 而 `fpath` 不会被导出，
连登录 shell 派生的子 shell 都会丢掉 Homebrew 补全目录与 mise 的 `chpwd` hook。

把这些幂等、无外部命令的设置全部放进 `.zshenv` 后，**登录与非登录 shell 行为完全一致**，
这类缺陷从架构上消失。实测启动耗时也因此趋同（登录 216ms / 非登录 211ms）。

需要外部命令的 `mise activate` 与 `direnv hook` 不能放 `.zshenv`（脚本每次启动都要读），
放进 `lib/hooks.zsh` 由 `.zshrc` 加载。mise shims 已由 `.zshenv` 放进 PATH，
所以脚本不依赖 hook 也能用到 mise 管理的运行时。

## 启动链路

```text
所有 zsh 进程：  .zshenv
交互式 shell：   .zshenv → .zshrc
                    ├─ lib/prompt.zsh    p10k instant prompt（必须最早，零前置输出）
                    ├─ lib/hooks.zsh     mise activate + direnv hook
                    ├─ zinit 引导
                    ├─ lib/core.zsh → completion.zsh → keybindings.zsh
                    ├─ lib/plugins.zsh   Turbo 延迟加载（首提示符后）
                    ├─ lib/tools/*.zsh   各自按命令存在性守卫
                    ├─ functions.zsh
                    └─ .p10k.zsh
```

## 缩写与函数的归属约定

| 类型 | 位置 | 判据 |
|---|---|---|
| 可展开缩写 | `lib/abbr.zsh` | 能写成「命令 + 参数」并在命令位置输入 |
| 函数 | `functions.zsh` | 含管道、引号、控制流，或需要交互确认 |

**不要在 `functions.zsh` 里定义 alias。** 同一个词同时存在 abbr 与 alias 时，
交互式走 abbr 展开、脚本走 alias 展开，会造成静默的语义分叉。

> **关键机制**：`zsh-abbr` v6 的 `_abbr:util_check_command` 会**静默拒绝**与已存在命令
> 同名的缩写（`ls`/`cat`/`grep`/`find`/`diff`/`du`/`top`/`ps`/`fd`/`cc`/`vi`/`vim` 等），
> 不加 `--force` 就永远不生效且无任何报错。`lib/plugins.zsh` 在加载 `lib/abbr.zsh`
> 期间临时置 `ABBR_FORCE=1`，加载完立即复位 —— 这样配置文件里的缩写全部生效，
> 而你手动执行 `abbr` 时仍能收到冲突警告。

## 日常用法

| 命令 | 作用 |
|---|---|
| `reload` | `exec zsh -l`，重载配置 |
| `take <目录>...` | 创建全部目录并进入最后一级 |
| `y [目录或查询]` | yazi；查询参数先走 zoxide，不改父 shell 目录 |
| `vf` | 用 Television 选文件，Neovim 打开 |
| `bak <file>` | 时间戳备份，冲突时追加序号 |
| `ginit` | 无 `.gitignore` 时从模板生成，然后 `git init` + 首次提交 |
| `up` | 依次更新 Homebrew、mise、uv、zinit、tldr；单步失败不中断 |
| `psk <pattern>` | `pgrep -f` 匹配并结束进程，真终端下先确认 |
| `pk <端口>` | 杀掉占用指定端口的进程 |
| `zshdiag` | 输出 zinit report 与状态 |

Git 缩写（`g`/`gs`/`gst`/`gco`/`gpl`/`gps` 等）、命令替代（`ls`→eza、`cat`→bat、
`grep`→rg、`find`→fd、`diff`→delta、`du`→dust、`top`→btop、`ps`→procs）
全部在 `lib/abbr.zsh`。完整清单、键位与环境变量见 [QUICKREF.md](QUICKREF.md)。

### 提示符

Powerlevel10k，Pure 风格、Snazzy 配色、无图标与无 Powerline 分隔符。
外观改 `.p10k.zsh`，新开 shell 生效。Git 状态由异步 `gitstatusd` 提供。

## 安装

只支持 **Apple Silicon macOS + Homebrew**。

```sh
git clone <repo> ~/.config/zsh
~/.config/zsh/install.sh            # 默认快速档
~/.config/zsh/install.sh --full     # 先跑 shuck，再跑完整 smoke
~/.config/zsh/install.sh --dry-run  # 只打印动作，不写盘，不要求已装 Homebrew
```

脚本会软链 `~/.zshenv` 与 `~/.zshrc`、创建 `local.zsh`、安装 Brewfile 工具与 mise 工具、
获取 zinit 并预热插件与提示符缓存，最后验证 `ZDOTDIR` 交接并跑 smoke。

> 脚本**不对核心配置做 `zcompile`**。实测：zsh 在 `source` 某文件时，只要同名源文件存在
> 就一定读源文件，不会因 `.zwc` 更新而改用 `.zwc`；删掉源文件后 `source` 直接报错。
> 因此对 `.zshenv`/`.zshrc`/`lib/*.zsh` 做 zcompile 产生的 `.zwc` 完全无效，
> 只会制造「改了没生效」的误判风险。

## 本地设置

`local.zsh` 由 `.zshenv` 加载 —— **每个 zsh 进程（含脚本、子进程）都能读到**，
所以密钥对脚本同样可用。该文件已被 `.gitignore` 排除，模板见 `local.zsh.example`。

硬约束：`local.zsh` **不得产生任何输出**（会破坏 p10k instant prompt 与管道语义），
**不得调用外部命令**（`.zshenv` 每个进程都读，fork 会拖慢脚本）。

## 测试

```zsh
mise run lint    # shuck check（唯一 lint；ShellCheck 不支持 Zsh）
mise run test    # ZDOTDIR=$PWD zsh test/smoke.zsh
mise run fmt     # shfmt -d .（只报告，不改写）
```

smoke 测试覆盖：文件与语法完整性、**三种 shell 的 PATH/fpath/EDITOR 一致性**、
mise hook 恰好注册一次、zoxide 只初始化一次、`Alt+1` 目录栈绑定、
**与系统命令同名的缩写必须生效**（防 `ABBR_FORCE` 回归）。
工具缺失只 WARN 不 FAIL —— 配置对这些工具都是条件加载的。
