#!/usr/bin/env zsh
# 安装本仓库配置、工具与锁定版本的 zinit，并运行完整 lint + smoke 门禁。

set -eu
set -o pipefail

# 锁定的 zinit 版本（升级时修改此 tag 后重跑 install.sh；日常 `up` 不替换 zinit 本体）。
ZINIT_VERSION='v3.17.2'

# ── 参数解析 ──
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
  --dry-run | -n) DRY_RUN=1 ;;
  --help | -h)
    print -r -- "用法：$0:t [--dry-run]"
    print -r -- '  --dry-run  只打印将执行的动作，不写盘（不要求已装 Homebrew）'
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

# ── dry-run 包装 ──
run_step() {
  if ((DRY_RUN)); then
    print -r -- "[dry-run] $*"
  else
    "$@"
  fi
}

# 幂等建立仓库软链：已指向源文件跳过；悬空或指向别处的软链先删再建；普通文件带时间戳备份后再建。
# 用 -ef 比较真实目标文件，兼容相对路径软链。
ensure_symlink() {
  local source="$1" target="$2" label="$3"
  if [[ -L "$target" && "$target" -ef "$source" ]]; then
    print -r -- "  ✓ $label 已软链到仓库"
    return 0
  fi
  if [[ -L "$target" ]]; then
    # 悬空或指向别处的软链：先移除再重建，避免 ln -s 报 File exists 导致 set -e 退出。
    run_step rm -f -- "$target"
  elif [[ -d "$target" ]]; then
    print -u2 -r -- "拒绝替换目录：$target（请先手动确认并移走）"
    return 1
  elif [[ -e "$target" ]]; then
    # 备份名带时间戳：重跑不会覆盖第一次留存的原始配置。
    local backup="$target.pre-repo.$(command date +%Y%m%d_%H%M%S).bak"
    run_step mv -- "$target" "$backup"
    print -r -- "  → 原 $label 已备份为 $backup"
  fi
  run_step mkdir -p -- "${target:h}"
  run_step ln -s "$source" "$target"
  print -r -- "  → 已软链 $label 到仓库"
}

# ── 首次启动预热 ──
# 在临时配置副本的 .zshrc 末尾注册一个排在 precmd 最后的 sentinel hook。
# zinit 的 Turbo 调度器 @zinit-scheduler 挂在 precmd_functions 中派发 wait'0' 任务（不保证在首位，
# sentinel 追加在末尾，触发时前面的 hook 与本轮调度均已执行）。
# XDG_STATE_HOME 指向临时目录，避免预热写入真实 HISTFILE 与 abbr 状态；DATA/CACHE 保留真实路径以预热插件与 init 缓存。
# 以 sentinel 就绪为准退出，不会因慢网络提前打断插件下载，也无需盲等固定秒数。
prefetch_runtime() {
  local tmp cfg pid i rc=0
  tmp=$(command mktemp -d "${TMPDIR:-/tmp}/zsh-prefetch.XXXXXX") || return 1
  cfg="$tmp/config"
  command mkdir -p "$cfg" "$cfg/mise" "$tmp/state"
  command cp -- "$repo_dir/.zshenv" "$repo_dir/.zshrc" "$repo_dir/starship.toml" \
    "$repo_dir/functions.zsh" "$cfg/"
  command cp -r "$repo_dir/lib" "$cfg/"
  # 复制全局 mise 配置：.zshenv 的 MISE_GLOBAL_CONFIG_FILE 指向 $ZSH_CONF_DIR/mise/config.toml，
  # 缺了它预热环境会指向不存在的路径，与真实启动不一致。
  if [[ -f "$repo_dir/mise/config.toml" ]]; then
    command cp -- "$repo_dir/mise/config.toml" "$cfg/mise/config.toml"
  fi
  # 不带 local.zsh（本机私设）；starship 配置已复制到临时目录供 STARSHIP_CONFIG 指向。
  command cat >> "$cfg/.zshrc" <<'EOF'

_zsh_prefetch_done() {
  add-zsh-hook -d precmd _zsh_prefetch_done 2>/dev/null
  # 非 PTY 回退分支不设置 sentinel：此时无文件可写，跳过写入直接退出即可。
  [[ -n ${ZSH_PREFETCH_SENTINEL:-} ]] && print -r -- done >| "$ZSH_PREFETCH_SENTINEL"
  exit 0
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_prefetch_done
EOF

  # 用 zsh 原生 `{ ... } always { ... }` 统一兜底：任意分支 return 或中断都回收子进程并清理 $tmp，
  # 无需在各提前返回分支手写 rm -rf。注意 zsh 关键字是 `always` 而非 `try`。
  {
    local timeout_ms=120000 poll_interval_ms=200
    integer max_ticks=$(( timeout_ms / poll_interval_ms ))
    if ! command -v script >/dev/null 2>&1; then
      print -u2 -r -- '警告：未找到 script 命令，回退为非 PTY 预热（Turbo 插件可能未在本次预热中加载）。'
      command env ZDOTDIR="$cfg" XDG_CONFIG_HOME="$config_home" XDG_DATA_HOME="$data_home" \
        XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$cache_home" \
        /bin/zsh -i -c exit >"$tmp/prefetch.log" 2>&1 || rc=$?
    else
      command env ZDOTDIR="$cfg" XDG_CONFIG_HOME="$config_home" XDG_DATA_HOME="$data_home" \
        XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$cache_home" \
        ZSH_PREFETCH_SENTINEL="$tmp/done" \
        script -q /dev/null /bin/zsh -i >"$tmp/prefetch.log" 2>&1 &
      pid=$!
      # 首次 clone 插件较慢，按命名超时常量上限等待；sentinel 就绪后 zsh 会自行 exit，script 随之结束。
      for (( i = 0; i < max_ticks; ++i )); do
        [[ -s "$tmp/done" ]] && break
        if ! kill -0 "$pid" 2>/dev/null; then break; fi
        command sleep $(( poll_interval_ms / 1000.0 ))
      done
      if [[ ! -s "$tmp/done" ]]; then
        print -u2 -r -- '预热超时或交互 shell 提前退出，日志：'
        command cat -- "$tmp/prefetch.log" >&2
        return 1
      fi
      wait "$pid" 2>/dev/null || rc=$?
    fi
    (( rc != 0 )) && command cat -- "$tmp/prefetch.log" >&2
    return $rc
  } always {
    if [[ -n "${pid:-}" ]]; then
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
    fi
    command rm -rf -- "$tmp"
  }
}

# ── 平台与依赖检查 ──
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || {
  print -u2 -r -- '此配置仅支持 Apple Silicon macOS。'
  exit 1
}
if ((! DRY_RUN)); then
  command -v brew >/dev/null || {
    print -u2 -r -- '请先安装 Homebrew。'
    exit 1
  }
fi

# ── 家目录入口 ──
print -r -- '链接入口文件…'
ensure_symlink "$repo_dir/.zshenv" "$HOME/.zshenv" ".zshenv"

# ── 全局 mise 配置软链（纳入仓库版本管理）──
if [[ -f "$repo_dir/mise/config.toml" ]]; then
  ensure_symlink "$repo_dir/mise/config.toml" "$config_home/mise/config.toml" "全局 mise/config.toml"
fi

# ── local.zsh ──
if [[ ! -f "$repo_dir/local.zsh" ]]; then
  if [[ -f "$repo_dir/local.zsh.example" ]]; then
    run_step cp -- "$repo_dir/local.zsh.example" "$repo_dir/local.zsh"
  else
    run_step touch "$repo_dir/local.zsh"
  fi
  ((DRY_RUN)) || print -r -- '  → 已创建 local.zsh（按需填入本机非敏感私有配置；密钥放 ~/.config/zsh-secrets/secrets.zsh）'
fi
if [[ -f "$repo_dir/local.zsh" ]]; then
  run_step chmod 600 "$repo_dir/local.zsh"
fi

# ── 安装工具 ──
run_step mkdir -p "$state_home/zsh"
run_step chmod 700 "$state_home/zsh"
# zsh-abbr 禁用持久化用的只读普通空文件（满足 -f 判断并阻断写入，避免 /dev/null 触发外部 mkdir/touch）。
if [[ ! -f "$state_home/zsh/abbr-empty-user" ]]; then
  run_step touch "$state_home/zsh/abbr-empty-user"
fi
run_step chmod 444 "$state_home/zsh/abbr-empty-user"
# 第三方 tap cask（NoLive）需先信任，否则 brew bundle 无法加载对应 cask。
run_step brew trust syscl/tap
run_step brew bundle --file "$repo_dir/Brewfile"
print -r -- '提示：NoLive 安装后需手动完成初始化与授权（可能弹出系统授权框）：nolive install && nolive grant'
(cd "$repo_dir" && run_step mise install)
# Python 层：uv 的默认解释器与常驻工具（uv 本身由 mise 管理）。
# 注：uv tool install 一次只接受单个包，多包同传会报 unexpected argument 并以 2 退出。
(cd "$repo_dir" && run_step mise exec -- uv python install --default 3.13)
for py_tool in ruff basedpyright yamllint fonttools; do
  (cd "$repo_dir" && run_step mise exec -- uv tool install --python 3.13 "$py_tool")
done

# ── zinit 引导与版本锁定 ──
zinit_root="$data_home/zinit"
zinit_bin="$zinit_root/bin"
if [[ -d "$zinit_bin/.git" ]]; then
  current_zinit_ref=$(command git -C "$zinit_bin" describe --tags --exact-match 2>/dev/null || true)
  if [[ "$current_zinit_ref" != "$ZINIT_VERSION" ]]; then
    print -r -- "将 zinit 对齐到锁定版本 $ZINIT_VERSION（当前：${current_zinit_ref:-非 tag HEAD}）…"
    run_step git -C "$zinit_bin" fetch --tags origin
    run_step git -C "$zinit_bin" checkout -q "$ZINIT_VERSION"
  else
    print -r -- "  ✓ zinit 已处于锁定版本 $ZINIT_VERSION"
  fi
elif [[ -e "$zinit_bin" ]]; then
  print -u2 -r -- "zinit 目录已存在但不是 Git 仓库：$zinit_bin"
  exit 1
else
  run_step mkdir -p "$zinit_root"
  run_step git clone --branch "$ZINIT_VERSION" --depth 1 https://github.com/zdharma-continuum/zinit.git "$zinit_bin"
fi

# ── zinit 字节码 ──
for zinit_file in "$zinit_bin"/*.zsh(N) "$zinit_bin"/share/git-process-output.zsh(N); do
  run_step zcompile -U "$zinit_file"
done

# 核心配置不做 zcompile：同名源文件存在时 zsh 只读源文件，.zwc 无效，
# 且会造成「改了没生效」的误判。

# ── 安装后验证（默认即完整门禁）──
if ((! DRY_RUN)); then
  print -r -- '预热 zinit 插件与首次启动缓存…'
  if ! prefetch_runtime; then
    print -u2 -r -- '预热失败：请检查网络与 zinit 目录权限后重跑 install.sh。'
    exit 1
  fi
  print -r -- '[ok] 插件缓存已预热'

  boot_zdotdir=$(env -u ZDOTDIR -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME \
    -u XDG_CACHE_HOME HOME="$HOME" PATH="$PATH" \
    zsh -c 'print -r -- ${ZDOTDIR:A}' 2>/dev/null)
  [[ "$boot_zdotdir" == "${repo_dir:A}" ]] || {
    print -u2 -r -- "引导验证失败：~/.zshenv 未把 ZDOTDIR 指到 ${repo_dir:A}（得到：${boot_zdotdir:-空}）"
    exit 1
  }
  print -r -- '[ok] 引导验证：ZDOTDIR 已通过 ~/.zshenv 解析到本仓库'

  (cd "$repo_dir" && mise run lint)
  env ZDOTDIR="$repo_dir" zsh "$repo_dir/test/smoke.zsh"
fi
