#!/usr/bin/env zsh
# 安装本仓库配置、Brewfile 工具与 zinit，并跑门禁验收。--dry-run 只排练，--full 扩大验收。

set -eu

# ── 运行模式 ──
DRY_RUN=0
FULL=0
for arg in "$@"; do
  case "$arg" in
  --dry-run | -n) DRY_RUN=1 ;;
  --full) FULL=1 ;;
  --help | -h)
    print -r -- "用法：$0:t [--dry-run] [--full]"
    print -r -- '  --dry-run  只打印将执行的动作，不写盘；--full  安装后运行 shuck 与完整 smoke'
    exit 0
    ;;
  *)
    print -u2 -r -- "未知选项：$arg"
    exit 2
    ;;
  esac
done

# ── 路径基准 ──
repo_dir="${0:A:h}"
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
cache_home="${XDG_CACHE_HOME:-$HOME/.cache}"
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

# ── 动作包装：dry-run 只打印，真实模式才执行 ──
run() {
  if ((DRY_RUN)); then
    print -r -- "[dry-run] $*"
  else
    "$@"
  fi
}

# ── 运行时预取：预热 zinit 插件与 Turbo 延迟加载缓存 ──
prefetch_runtime() {
  local tmp cfg rc
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/zsh-prefetch.XXXXXX") || return 1
  cfg="$tmp/config"
  command mkdir -p "$cfg"
  command cp -- "$repo_dir/.zshenv" "$repo_dir/.zshrc" \
    "$repo_dir/functions.zsh" "$cfg/" 2>/dev/null || true
  command cp -r "$repo_dir/lib" "$cfg/" 2>/dev/null || true
  # 不带 local.zsh（本机私设）；starship 从家目录软链读配置。
  if command -v script >/dev/null 2>&1; then
    command script -q /dev/null env -u _ZDOT_PROFILE_LOADED \
      ZDOTDIR="$cfg" XDG_CONFIG_HOME="$config_home" XDG_DATA_HOME="$data_home" \
      XDG_STATE_HOME="$state_home" XDG_CACHE_HOME="$cache_home" \
      zsh -i -c exit >>"$tmp/prefetch.log" 2>&1
  else
    env -u _ZDOT_PROFILE_LOADED \
      ZDOTDIR="$cfg" XDG_CONFIG_HOME="$config_home" XDG_DATA_HOME="$data_home" \
      XDG_STATE_HOME="$state_home" XDG_CACHE_HOME="$cache_home" \
      zsh -i -c exit >>"$tmp/prefetch.log" 2>&1
  fi
  rc=$?
  ((rc != 0)) && command cat -- "$tmp/prefetch.log" >&2
  command rm -rf -- "$tmp"
  return $rc
}

# ── 前置条件：Apple Silicon + Homebrew ──
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || {
  print -u2 -r -- '此配置仅支持 Apple Silicon macOS。'
  exit 1
}
# dry-run 不要求 brew，方便排练。
if ((! DRY_RUN)); then
  command -v brew >/dev/null || {
    print -u2 -r -- '请先安装 Homebrew。'
    exit 1
  }
fi

# ── 软链接入口文件 ──
# .zshenv 负责把 ZDOTDIR 指到本仓库；.zshrc 是 ZDOTDIR 未生效时的兜底；
# starship.toml 在 $XDG_CONFIG_HOME 下，需要单独处理。
print -r -- "链接入口文件…"
for rcfile in .zshenv .zshrc; do
  target="$HOME/$rcfile"
  source_file="$repo_dir/$rcfile"
  if [[ -L "$target" && -e "$target" && "$target:A" == "$source_file:A" ]]; then
    print -r -- "  ✓ $rcfile 已正确链接"
  elif [[ ! -e "$target" && ! -L "$target" ]]; then
    run ln -s "$source_file" "$target" && print -r -- "  → 已链接 $rcfile"
  else
    print -u2 -r -- "  ⚠ 保留现有 $target（手动处理）"
  fi
done

# starship 配置
starship_target="$config_home/starship.toml"
starship_source="$repo_dir/starship.toml"
if [[ -L "$starship_target" && -e "$starship_target" && "$starship_target:A" == "$starship_source:A" ]]; then
  print -r -- "  ✓ starship.toml 已正确链接"
elif [[ ! -e "$starship_target" && ! -L "$starship_target" ]]; then
  run mkdir -p "$config_home"
  run ln -s "$starship_source" "$starship_target" && print -r -- "  → 已链接 starship.toml"
elif [[ -f "$starship_target" && ! -L "$starship_target" ]]; then
  print -u2 -r -- "  ⚠ 保留现有 $starship_target（若要入库：mv 到 $starship_source 后重建软链）"
else
  print -u2 -r -- "  ⚠ 保留现有 $starship_target（手动处理）"
fi

# ── 首次创建 local.zsh（从模板复制，不入库）──
if [[ ! -f "$repo_dir/local.zsh" ]]; then
  if [[ -f "$repo_dir/local.zsh.example" ]]; then
    run cp -- "$repo_dir/local.zsh.example" "$repo_dir/local.zsh"
  else
    run touch "$repo_dir/local.zsh"
  fi
  print -r -- "  → 已创建 local.zsh（从 local.zsh.example 复制，按需填入密钥）"
fi

# ── 安装工具 ──
run mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/zsh"
run brew bundle --file "$repo_dir/Brewfile"
(cd "$repo_dir" && run mise install)

# ── zinit 引导器 ──
zinit_root="$data_home/zinit"
zinit_bin="$zinit_root/bin"
if [[ -d "$zinit_bin/.git" ]]; then
  if ! run git -C "$zinit_bin" pull --ff-only; then
    print -u2 -r -- "zinit 更新失败：$zinit_bin"
    print -u2 -r -- '  通常是本地有改动或分支分叉，请先手动 git -C 检查，修好后再重跑。'
    exit 1
  fi
elif [[ -e "$zinit_bin" ]]; then
  print -u2 -r -- "zinit 目录已存在但不是 Git 仓库：$zinit_bin"
  exit 1
else
  run mkdir -p "$zinit_root"
  run git clone https://github.com/zdharma-continuum/zinit.git "$zinit_bin"
fi

# ── zinit 字节码 ──
for zinit_file in "$zinit_bin"/*.zsh(N) "$zinit_bin"/share/git-process-output.zsh(N); do
  run zcompile -U "$zinit_file"
done

# ── 核心配置不做 zcompile ──
# 实测：同名源文件存在时 zsh 只读源文件，.zwc 永远不会被用到，只会造成「改了没生效」的误判。

# ── 安装后门禁 ──
if ((! DRY_RUN)); then
  print -r -- '预热 zinit 插件与 Turbo 延迟加载缓存…'
  if ! prefetch_runtime; then
    print -u2 -r -- '预热失败：请检查网络与 zinit 目录权限后重跑 install.sh。'
    exit 1
  fi
  print -r -- '[ok] 插件缓存已预热'

  # 验证引导：干净环境起 shell，确认 ~/.zshenv 把 ZDOTDIR 指到本仓库
  boot_zdotdir=$(env -u ZDOTDIR -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME \
    -u XDG_CACHE_HOME -u _ZDOT_PROFILE_LOADED HOME="$HOME" PATH="$PATH" \
    zsh -c 'print -r -- ${ZDOTDIR:A}' 2>/dev/null)
  [[ "$boot_zdotdir" == "${repo_dir:A}" ]] || {
    print -u2 -r -- "引导验证失败：~/.zshenv 未把 ZDOTDIR 指到 ${repo_dir:A}（得到：${boot_zdotdir:-空}）"
    exit 1
  }
  print -r -- '[ok] 引导验证：ZDOTDIR 已通过 ~/.zshenv 解析到本仓库'

  # Smoke 测试
  if ((FULL)); then
    (cd "$repo_dir" && mise exec -- shuck check)
    env ZDOTDIR="$repo_dir" XDG_DATA_HOME="$data_home" zsh "$repo_dir/test/smoke.zsh"
  else
    env ZDOTDIR="$repo_dir" XDG_DATA_HOME="$data_home" zsh "$repo_dir/test/smoke.zsh"
  fi
fi
