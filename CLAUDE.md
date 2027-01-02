# CLAUDE.md - 全局配置规则

## 语言设置

**始终使用中文与我对话** — 所有回复、解释、代码注释、文档均使用中文。

## 项目上下文

这是我的 zsh 配置仓库 (`~/.config/zsh`)，单一维护目录：

```text
~/.config/zsh/                    ← 唯一维护目录（Git 仓库根）
├── .zshenv                       ← 所有 zsh 进程：XDG/ZSH_CONF_DIR/ZDOTDIR/PATH/fpath/EDITOR/local.zsh
├── .zshrc                        ← 仅交互：init-cache → core → zinit → 各模块 → starship → secrets
├── starship.toml                 ← starship 提示符配置（由 .zshenv 的 STARSHIP_CONFIG 指向）
├── functions.zsh                 ← 全部个人函数（不含任何 alias）
├── mise/
│   └── config.toml               ← 全局 mise 运行时配置（软链自 ~/.config/mise/config.toml，minimum_release_age=7d）
├── lib/                          ← 模块化配置片段
│   ├── init-cache.zsh            ← _zsh_cached_init 缓存函数（必须最先加载，供 completion/tools/env-hooks/.zshrc 使用）
│   ├── core.zsh                  ← 核心选项、历史、目录栈、通用键位与基础 widget
│   ├── completion.zsh            ← 补全初始化（zstat 检查 dump 新鲜度、compinit、carapace、fzf-tab）
│   ├── plugins.zsh               ← 插件加载（视觉类 Turbo 延迟；全部插件 ver pin 到已验证 commit）
│   ├── abbr.zsh                  ← 全部可展开缩写（唯一来源；同时维护公开关联数组 _ZSH_ABBR_MAP 供 YSU/smoke 查询）
│   ├── env-hooks.zsh             ← mise activate（_zsh_cached_init + _ZSH_INIT_CACHE_FILTER 剔除 PATH 快照行，同步缓存）
│   ├── ysu-abbr.zsh              ← YSU wrapper（包装 abbr-expand-line 记录 _ysu_abbr_keys；O(1) 查表防自指；跳过 1 字符缩写降噪）
│   └── tools.zsh                 ← zoxide / tv / lazygit / zellij（init 走 _zsh_cached_init）
├── local.zsh                     ← 机器专用（非敏感私有变量、额外 PATH、实验开关），**不入库、不放密钥**
├── local.zsh.example             ← local.zsh 的模板
├── Brewfile / mise.toml / shuck.toml / install.sh / README.md
├── test/unit.zsh                 ← 纯逻辑/mock 单元测试（CI 可运行）
└── test/smoke.zsh                ← 安装后验收测试（隔离 HISTFILE 与 CACHE，校验真实历史零污染）

~/                              ← 只放一个软链
└── .zshenv → ~/.config/zsh/.zshenv     ← 必需：负责把 ZDOTDIR 指向本仓库

外部但由本配置约定使用：
~/.config/zsh-secrets/secrets.zsh ← API Key 等敏感密钥（目录 700、文件 600），仅 .zshrc 交互 shell 加载
~/.local/state/zsh/abbr-empty-user ← 444 只读普通空文件，作为 ABBR_USER_ABBREVIATIONS_FILE 禁用 abbr 持久化
```

## 架构原则

- **只有两个入口文件**（`.zshenv` + `.zshrc`），**没有 `.zprofile`**，`NO_GLOBAL_RCS` 屏蔽全局 rc。
- **单一事实来源**：只维护 `~/.config/zsh`，家目录仅保留 `~/.zshenv` 软链；全局 mise 配置软链自仓库 `mise/config.toml`。
- **职责边界**：
  - `.zshenv` — 所有 zsh 进程。XDG/ZSH_CONF_DIR/ZDOTDIR/PATH/fpath/EDITOR/STARSHIP_CONFIG/工具 XDG 落点/非敏感 `local.zsh`。
    **硬约束：零外部命令、零输出、幂等**
  - `.zshrc` — 仅交互体验。init 缓存、zinit 引导、提示符、键位、同步 hooks 与交互密钥。
  - `lib/env-hooks.zsh` — `mise activate` **同步加载**（不走 Turbo null 插件，否则 `zsh -i -c` 拿不到 `JAVA_HOME`；zinit Turbo 任务在 `-i -c` 下不派发）。
- **路径引用**：内部 `source` 与配置路径一律用 `$ZSH_CONF_DIR`（由 `.zshenv` 的 `${(%):-%x}` 解析并处理前导 `~`），不要依赖可能被外部终端集成临时改写的 `$ZDOTDIR`。
- **PATH 清洗**：`lib` 外的地方不重复改基础 PATH；`_zsh_path_reset` 在 `.zshenv` 与 zinit 之后调用，采用**保序清洗**：空 PATH 时按 seed 顺序兜底；非空时继承与 `local.zsh` 的条目保持原顺序（仅过滤非绝对/不存在目录与 zinit polaris），再把缺失的基础/系统目录**追加到末尾**（不前置，避免最小 PATH 下 `/usr/local/bin`、`/usr/sbin` 反超已有的 `/opt/homebrew/bin`），最后 `typeset -gU` 去重。`local.zsh` 需要优先的目录必须前置 `path=(dir $path)`，不能 `path+=`（会被 `/opt/homebrew/bin` 遮蔽）。`ZPFX` 指向缓存目录避免 polaris/bin 插入 PATH。
- **工具管理分工**：`Brewfile` 管系统/终端工具与 macOS 系统增强 cask（`syscl/tap/nolive`，第三方 tap 需先 `brew trust syscl/tap`，安装后一次性执行 `nolive install && nolive grant`，仅授予受限偏好项访问），全局 `mise/config.toml` 管非 Python 运行时/开发工具链与 `uv`；Python 解释器与 Python 工具由 `uv` 管理，不走 mise。Brewfile 与实际 brew leaves 保持一致，`brew bundle check` 通过。
- **Apple Silicon 固定**：PATH 硬编码 `/opt/homebrew`，无跨平台兼容层。
- **插件与版本锁定**：全部 zinit 插件均用 `ver'<commit sha>'` 锁定；映射表 `_ZSH_PLUGIN_PINS` 必须与加载行一致。`up` 不更新任何插件，升级需改 sha 后跑 `mise run test`。`zinit` 本体由 `install.sh` 的 `ZINIT_VERSION`（当前 `v3.17.2`）锁定。mise 工具全部锁精确版本，`up` 用 `mise upgrade --bump` 升级并写回配置。
- **zsh-abbr 持久化禁用**：`ABBR_USER_ABBREVIATIONS_FILE` 指向 `$XDG_STATE_HOME/zsh/abbr-empty-user`（444 只读普通空文件），**不要用 `/dev/null`**（字符设备不满足插件的 `-f` 检查，会导致每次启动执行外部 `mkdir -p`/`touch` 与文件锁，拖慢启动约 45ms）。
- **补全引擎**：carapace 为主接管主流命令补全，`cd`/`abbr` 等保留原生补全，`zsh-completions` 不在配置中；`compinit` 用 `-C` 跳过 `compaudit`（本机已验证无告警），dump 新鲜度由 `completion.zsh` 的 `zstat` mtime 对比保证。
- **缩写/函数单一归属**：可展开的归 `lib/abbr.zsh`，含控制流的归 `functions.zsh`；不在 `functions.zsh` 写 alias。
- **密钥安全**：任何 API Key/Token 绝不写入 `.zshenv` 或 `local.zsh`（两者会被非交互 zsh 脚本读取，容易经子进程泄漏）；统一放 `~/.config/zsh-secrets/secrets.zsh` 并在 `.zshrc` 末尾加载。加载前校验权限（group/other 有任何权限位则告警并跳过加载）。

## 变更约束

1. 修改启动文件前先阅读现有文件，保持职责边界。
2. 新增非敏感环境变量 / PATH / fpath → `.zshenv`；新增密钥 → 外部 `secrets.zsh`。
3. 新增交互外部命令 hook → `lib/env-hooks.zsh`（同步、统一走 `_zsh_cached_init` 缓存；若缓存脚本含固化 `PATH` 快照，用 `_ZSH_INIT_CACHE_FILTER` 过滤钩子剔除或避免恢复旧 PATH）。
4. 新增可展开缩写 → `lib/abbr.zsh`（同步写入 `_ZSH_ABBR_MAP` 与 session 字典；管道/组合缩写仅限无参调用，带文件参数的用函数如 `jsonl`）；新增函数 → `functions.zsh`。
5. 机器专用 / 实验性非敏感配置 → `local.zsh`（不入库，用 `local.zsh.example` 作模板）。
6. 所有变更通过 `shuck + rumdl` lint（`shuck.toml` / `.rumdl.toml` 规则）、`mise run test_unit` 与完整 smoke（`mise run test`）。
7. 不要在 `_zsh_cached_init` 内使用 `emulate -L zsh`（开启 `LOCAL_OPTIONS` 会把被 source 脚本里的 `setopt`，例如 starship 的 `promptsubst`，在函数返回时还原成 off）。
8. 缓存 `mise activate` 或修改 `lib/abbr.zsh` / `lib/ysu-abbr.zsh` 时，保持 smoke 中的 hook 精确计数、PATH 保留、过滤钩子与 YSU 防自指/降噪断言通过。
9. 危险操作（reset/clean/force push/amend/prune 等）必须实现为带确认的函数，非 TTY 拒绝，不能做成无护栏缩写。

## 更新流程

```bash
mise run lint        # shuck check + rumdl check
mise run test_unit   # 纯逻辑/mock 单元测试（CI）
mise run test        # smoke（隔离 HISTFILE/CACHE，含 pk 安全、密钥分层、YSU、abbr 等断言）zsh -i -c exit       # 交互式启动无报错、无输出泄漏
./install.sh         # 修改 install.sh / zinit 版本后跑完整安装与预热验证
nolive install && nolive grant  # 新装 NoLive cask 后的一次性初始化与授权（GUI 确认）
```

## 禁止事项

- 在 `.zshenv` 调用外部命令或产生输出（会拖慢每个 zsh 进程、破坏管道与提示符渲染）
- 在 `.zshenv` 之外设置 PATH / fpath / EDITOR 等基础环境
- 把密钥写进 `.zshenv`、`local.zsh` 或任何入库文件
- 在 `functions.zsh` 定义 alias（与 abbr 同名会造成交互/脚本语义分叉）
- 新增 `.zprofile`（登录/非登录 shell 行为分叉的根源）
- 对 `.zshenv` / `.zshrc` / `lib/*.zsh` 做 `zcompile`（实测同名源文件存在时无效，只制造「改了没生效」误判）
- 用 `auto` git 提交/推送代替用户审查（除非用户明确要求）

## 固化规则

- `cc`/`ccc`/`ccr` 是固定缩写，直接展开为 `lib/abbr.zsh` 中既定的 Claude Code 命令。
  所有缩写直接写入 zsh-abbr 的 session 字典，不经过同名命令检查。

## 详细文档

键位速查、缩写清单、插件用法、排障指南等见 [README.md](README.md)。
