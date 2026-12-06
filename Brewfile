# Homebrew bundle 清单：列出别名与函数依赖的命令行工具。
# 由 `brew bundle --file Brewfile` 安装。
# 存在意义：新机器一条命令装齐工具，依赖声明可被核对，不靠口口相传。
#
# 注意：清单里的包不只被 zsh 配置引用 —— 例如 difftastic 由 ~/.gitconfig 的
# dft/dfts/dshow/dlog 别名使用（提供 difft 二进制），p7zip 提供 extract() 需要的 7z。
# 判断「是否可删」时必须同时检查 .gitconfig 与其他 dotfile，不能只看本仓库的 .zsh 文件。

# ── 查看与格式化 ──
brew "bat"
brew "delta"
brew "difftastic"
brew "dust"
brew "eza"

# ── 补全引擎 ──
brew "carapace"

# ── Git 工作流与交互式选择 ──
brew "television"
brew "fd"
brew "ripgrep"
brew "gh"
brew "git"
brew "lazygit"

# ── 运行时、软件包与网络工具 ──
brew "mise"
brew "neovim"
brew "tlrc"
brew "uv"
brew "direnv"   # lib/hooks.zsh 的 direnv hook 依赖；缺失时 hook 会静默不生效

# ── 终端体验与目录跳转 ──
brew "fzf"   # fzf-tab 的渲染后端
brew "yazi"
brew "zellij"
brew "zoxide"

# ── 系统监控 ──
brew "btop"
brew "procs"

# ── 实用工具 ──
brew "fastfetch"
brew "httpie"
brew "jq"
brew "yq"
brew "unzip"
brew "p7zip"
brew "coreutils"
brew "gnu-sed"
brew "gnu-tar"
brew "shfmt"
