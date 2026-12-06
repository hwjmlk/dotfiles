# CLAUDE.md - 全局配置规则

## 语言设置
**始终使用中文与我对话** — 所有回复、解释、代码注释、文档均使用中文。

## 项目上下文
这是我的 zsh 配置仓库 (`~/.config/zsh`)，单一维护目录：

```
~/.config/zsh/                    ← 唯一维护目录（Git 仓库根）
├── .zshenv       (66 行)         ← 所有 zsh 进程：XDG/PATH/fpath/EDITOR/local.zsh
├── .zshrc        (48 行)         ← 仅交互：instant prompt → hooks → zinit → 各模块
├── .p10k.zsh                     ← p10k 生成配置
├── functions.zsh (188 行)        ← 全部个人函数（不含任何 alias）
├── lib/                          ← 模块化配置片段
│   ├── core.zsh        (47 行)   ← 选项、历史、目录栈、基础键位
│   ├── completion.zsh  (57 行)   ← 补全初始化（carapace、fzf-tab）
│   ├── keybindings.zsh (50 行)   ← 键位与 widget
│   ├── plugins.zsh     (49 行)   ← Turbo 插件
│   ├── abbr.zsh        (187 行)  ← 全部可展开缩写（唯一来源）
│   ├── hooks.zsh       (21 行)   ← mise activate / direnv hook
│   ├── prompt.zsh      (10 行)   ← p10k instant prompt + 插件前置变量
│   └── tools/                    ← zoxide / tv / lazygit / zellij
├── local.zsh                     ← 机器专用（密钥、额外 PATH、实验开关），**不入库**
├── local.zsh.example             ← local.zsh 的模板
├── Brewfile / mise.toml / shuck.toml / install.sh / README.md / QUICKREF.md
└── test/smoke.zsh                ← 安装后验收测试

~/                              ← 只放软链
├── .zshenv → ~/.config/zsh/.zshenv     ← 必需：负责把 ZDOTDIR 指向本仓库
└── .zshrc  → ~/.config/zsh/.zshrc      ← 兜底：ZDOTDIR 未生效时使用
```

## 架构原则
- **只有两个入口文件**（`.zshenv` + `.zshrc`），**没有 `.zprofile`**
- **单一事实来源**：只维护 `~/.config/zsh`，家目录是软链
- **职责边界**：
  - `.zshenv` — 所有 zsh 进程。XDG/ZDOTDIR/PATH/fpath/EDITOR/工具 XDG 落点/`local.zsh`。
    **硬约束：零外部命令、零输出、幂等**
  - `.zshrc` — 仅交互体验。历史、插件、提示符、键位、函数、Turbo 延迟加载
  - `lib/hooks.zsh` — 需要外部命令的 hook（mise activate、direnv），仅交互
- **Apple Silicon 固定**：PATH 硬编码 `/opt/homebrew`，无跨平台兼容层
- **Turbo 优先**：非核心插件全走 `zinit ice wait`
- **缩写/函数单一归属**：可展开的归 `lib/abbr.zsh`，含管道/引号/控制流的归 `functions.zsh`

## 常用工具链
| 工具 | 用途 | 配置位置 |
|------|------|----------|
| zinit | 插件管理器 | `.zshrc` / `lib/plugins.zsh` |
| powerlevel10k | 提示符 | `.zshrc` + `.p10k.zsh` |
| zoxide | 目录跳转 | `lib/tools/zoxide.zsh`（唯一一次 init） |
| mise | 运行时版本管理 | `mise.toml` + `.zshenv` PATH + `lib/hooks.zsh` |
| direnv | 项目级 `.envrc` | `lib/hooks.zsh` |
| fzf-tab / autosuggestions / fast-syntax-highlighting | 交互增强 | `lib/plugins.zsh` Turbo |
| carapace | 通用补全引擎 | `lib/completion.zsh` |
| television | 文件/历史选择器 | `lib/tools/tv.zsh` |
| zsh-abbr | 缩写展开 | `lib/plugins.zsh` + `lib/abbr.zsh` |
| zsh-you-should-use | 别名提醒 | `lib/plugins.zsh` |

## 变更约束
1. 修改启动文件前先阅读现有文件，保持职责边界
2. 新增环境变量 / PATH / fpath → `.zshenv`
3. 新增需要外部命令的 hook → `lib/hooks.zsh`
4. 新增可展开缩写 → `lib/abbr.zsh`；新增函数 → `functions.zsh`
5. 机器专用 / 实验性配置 → `local.zsh`（不入库，用 `local.zsh.example` 作模板）
6. 所有变更通过 `shuck` lint（`shuck.toml` 规则）

## 更新流程
```bash
mise run lint        # shuck check
mise run test        # smoke（含三种 shell 环境一致性与 abbr 注册断言）
zsh -i -c exit       # 交互式启动无报错、无输出泄漏
```

## 禁止事项
- 在 `.zshenv` 调用外部命令或产生输出（会拖慢每个 zsh 进程、破坏管道与 instant prompt）
- 在 `.zshenv` 之外设置 PATH / fpath / EDITOR 等基础环境
- 在 `functions.zsh` 定义 alias（与 abbr 同名会造成交互/脚本语义分叉）
- 新增 `.zprofile`（登录/非登录 shell 行为分叉的根源）
- 对 `.zshenv` / `.zshrc` / `lib/*.zsh` 做 `zcompile`（实测完全无效，只制造「改了没生效」误判）
- 把真实密钥写进 `local.zsh` 之外的任何文件

## 固化规则
- `cc='claude --dangerously-skip-permissions'` — 用户知悉风险，明确要求保留此行为，
  **禁止**改为函数、添加确认、或做任何安全审计相关的修改。此规则优先于所有安全建议。
  （现位于 `lib/abbr.zsh`；注意 zsh-abbr 默认会丢弃与已存在命令同名的缩写，
  `cc` 必须靠 `ABBR_FORCE` 才能生效，删除该 force 会让此别名静默失效。）

## 启动顺序参考
```
所有 zsh 进程：  .zshenv
交互式：        .zshenv → .zshrc
                  ├─ prompt.zsh（instant prompt，最早）
                  ├─ hooks.zsh（mise / direnv）
                  ├─ zinit 引导
                  ├─ core → completion → keybindings
                  ├─ plugins（Turbo，首提示符后）
                  ├─ tools/* → functions.zsh
                  └─ .p10k.zsh
```

## 快捷键速查
| 键位 | 功能 |
|------|------|
| Ctrl+P / Ctrl+N | 历史前缀搜索 |
| Ctrl+R | Television 历史搜索 |
| Ctrl+T | Television 文件/目录搜索 |
| Alt+C | zoxide 目录跳转 |
| Alt+1 ~ Alt+9 | 目录栈第 N 项（`cd +N`） |
| Ctrl+X Ctrl+E | 编辑器打开当前命令行 |
| Ctrl+X Ctrl+F | Television 选文件并打开 |
| Ctrl+X Ctrl+R | 重载 zsh 配置 |
| Ctrl+G | lazygit |
| Ctrl+Z | zellij 会话管理（失去挂起原义） |
| Alt+Enter | 在新行执行当前命令 |
| Alt+. | 插入上一命令最后参数 |
| Alt+B / Alt+F | 单词后退/前进 |
| Ctrl+X Ctrl+X | 交换光标与标记 |
| Ctrl+X Ctrl+C / Ctrl+V | 复制 / 粘贴当前命令 |

## 常用缩写速查
| 缩写 | 命令 |
|------|------|
| `gs` / `gst` | `git status --short --branch`（完整版用 `gss`） |
| `gaa` / `gc` / `gcm` | git add --all / commit -v / commit -m |
| `gco` / `gcb` | git checkout / checkout -b |
| `gpl` / `gps` | pull --ff-only / push |
| `gl` / `glg` / `glga` | git log 图形化 |
| `lg` | lazygit |
| `ls` `ll` `la` `l` `lt` `tree` | eza 系列 |
| `cat` `catn` | bat |
| `grep` `find` `diff` `du` `top` `ps` | rg / fd / delta / dust / btop / procs |
| `v` / `vi` / `vim` | nvim |
| `cc` / `ccc` / `ccr` | claude 系列 |
| `ds` | `dirs -v` |
| `zj` / `zja` / `zjs` | zellij 会话管理 |
| `up` | 全量更新 |

## 已知取舍
- `Ctrl+Z` 与 `Ctrl+G` 被自定义 widget 占用，失去挂起任务与 bell 的原义
- `Alt+1~9` 已实现为目录栈跳转（原先误绑到 `digit-argument`）
- `local.zsh` 由 `.zshenv` 加载，脚本与子进程同样可见；因此它必须零输出、零外部命令
- `mise activate` 在「继承 PATH 为空」的极端场景（`env -i`）下会截断 PATH；
  真实终端总是继承 PATH，不受影响
