# CLAUDE.md - 全局配置规则

## 语言设置
**始终使用中文与我对话** — 所有回复、解释、代码注释、文档均使用中文。

## 项目上下文
这是我的 zsh 配置仓库 (`~/.config/zsh`)，单一维护目录：

```
~/.config/zsh/                    ← 唯一维护目录（Git 仓库根）
├── .zshenv                       ← 所有 zsh 进程：XDG/PATH/fpath/EDITOR/local.zsh
├── .zshrc                        ← 仅交互：zinit → 各模块 → starship
├── starship.toml                 ← starship 提示符配置（由 .zshenv 的 STARSHIP_CONFIG 指向）
├── functions.zsh                 ← 全部个人函数（不含任何 alias）
├── lib/                          ← 模块化配置片段
│   ├── core.zsh                  ← 核心选项、历史、目录栈、通用键位与基础 widget
│   ├── completion.zsh            ← 补全初始化（carapace、fzf-tab）
│   ├── plugins.zsh               ← 插件加载（视觉类 Turbo 延迟；zsh-abbr 同步；null 插件加载 hooks）
│   ├── abbr.zsh                  ← 全部可展开缩写（唯一来源）
│   ├── hooks.zsh                 ← mise activate / direnv hook（由 plugins.zsh 的 null 插件延迟加载）
│   ├── ysu-abbr.zsh              ← YSU wrapper（检测 abbr 缩写；抑制自指提醒）
│   └── tools.zsh                 ← zoxide / tv / lazygit / zellij
├── local.zsh                     ← 机器专用（私有变量、额外 PATH、实验开关），**不入库**
├── local.zsh.example             ← local.zsh 的模板
├── Brewfile / mise.toml / shuck.toml / install.sh / README.md
└── test/smoke.zsh                ← 安装后验收测试

~/                              ← 只放一个软链
└── .zshenv → ~/.config/zsh/.zshenv     ← 必需：负责把 ZDOTDIR 指向本仓库
```

## 架构原则
- **只有两个入口文件**（`.zshenv` + `.zshrc`），**没有 `.zprofile`**
- **单一事实来源**：只维护 `~/.config/zsh`，家目录仅保留 `~/.zshenv` 软链
- **职责边界**：
  - `.zshenv` — 所有 zsh 进程。XDG/ZDOTDIR/PATH/fpath/EDITOR/STARSHIP_CONFIG/工具 XDG 落点/`local.zsh`。
    **硬约束：零外部命令、零输出、幂等**
  - `.zshrc` — 仅交互体验。zinit 引导、提示符、键位（插件细节见 `lib/plugins.zsh`）
  - `lib/hooks.zsh` — 需要外部命令的 hook（mise activate、direnv），仅交互，由 null 插件延迟到首 prompt 后加载
- **工具管理分工**：`Brewfile` 管系统/终端工具，全局 `~/.config/mise/config.toml` 管语言运行时；Brewfile 与实际 brew leaves 保持一致，`brew bundle check` 通过
- **Apple Silicon 固定**：PATH 硬编码 `/opt/homebrew`，无跨平台兼容层
- **插件加载策略**：视觉类插件用 Turbo `wait'0'` 延迟加载；`zsh-abbr` 同步加载，使缩写对交互式 shell 立即可用（见 `lib/plugins.zsh`）
- **补全单一引擎**：carapace 统一接管全部命令的补全；`zsh-completions` 与静态补全不在配置中
- **缩写/函数单一归属**：可展开的归 `lib/abbr.zsh`，含控制流的归 `functions.zsh`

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
- 在 `.zshenv` 调用外部命令或产生输出（会拖慢每个 zsh 进程、破坏管道与提示符渲染）
- 在 `.zshenv` 之外设置 PATH / fpath / EDITOR 等基础环境
- 在 `functions.zsh` 定义 alias（与 abbr 同名会造成交互/脚本语义分叉）
- 新增 `.zprofile`（登录/非登录 shell 行为分叉的根源）
- 对 `.zshenv` / `.zshrc` / `lib/*.zsh` 做 `zcompile`（实测完全无效，只制造「改了没生效」误判）
- 把本机私有配置写进 `local.zsh` 之外的任何文件

## 固化规则
- `cc`/`ccc`/`ccr` 是固定缩写，直接展开为 `lib/abbr.zsh` 中既定的 Claude Code 命令。
  所有缩写直接写入 zsh-abbr 的 session 字典，不经过同名命令检查。

## 详细文档
键位速查、缩写清单、插件用法、排障指南等见 [README.md](README.md)。
