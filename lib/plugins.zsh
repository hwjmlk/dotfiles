# ~/.config/zsh/lib/plugins.zsh —— zinit 插件清单。
# 视觉类插件用 Turbo wait'0' 延迟到首个 prompt 前调度，不占交互启动耗时。
# zsh-abbr 同步加载：缩写需在 -i -c 脚本中同样可用，且其开销很小（约 3ms）。
# 所有插件均 ver pin 到已验证 commit；up 不更新插件，升级需修改下方 sha 后跑 mise run test。
# 映射表供文档/测试校验，必须与下方 zinit light 前的 ver 一致。
typeset -gA _ZSH_PLUGIN_PINS=(
  Aloxaf/fzf-tab 291ed60301aa26b20159aca0c37d2c0df0c56cc7
  zsh-users/zsh-autosuggestions 85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5
  zdharma-continuum/fast-syntax-highlighting 4672ad5dd9ad68a7effc1476d65afb7c584ce2b3
  MichaelAquilina/zsh-you-should-use 5f3d129864ee4505043d88c3486224f1d75b692e
  olets/zsh-abbr ddd0b1b739c4924e7f47d8e34283f113d5ba26cf
)
(( $+functions[zinit] )) || return 0

# 关闭 zsh-abbr 的用户文件持久化：缩写唯一来源是 lib/abbr.zsh，
# 防止交互式 abbr add 写入用户文件形成第二事实来源。
# 注意指向只读普通空文件而非 /dev/null：zsh-abbr 用 [[ -f ]] 判断，字符设备 /dev/null 不满足 -f，
# 每次启动都会落入外部 mkdir/touch 与文件锁分支（额外 ~45ms）；444 普通文件满足 -f 且写入被系统拒绝。
typeset -g ABBR_USER_ABBREVIATIONS_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/abbr-empty-user"
if [[ ! -e "$ABBR_USER_ABBREVIATIONS_FILE" ]]; then
  print -n '' >| "$ABBR_USER_ABBREVIATIONS_FILE" 2>/dev/null || true
fi
# 每次启动强制 444（zsh/files 内建，零 fork）：即使文件被恢复为可写，也阻断 abbr add 形成第二事实来源。
zmodload -F zsh/files b:zf_chmod 2>/dev/null && zf_chmod 444 "$ABBR_USER_ABBREVIATIONS_FILE" 2>/dev/null
typeset -g ABBR_QUIETER=1

# fzf-tab：补全菜单增强。
zinit ice wait'0' lucid ver'291ed60301aa26b20159aca0c37d2c0df0c56cc7'
zinit light Aloxaf/fzf-tab

# zsh-autosuggestions：行内历史建议。
zinit ice wait'0' lucid atload'_zsh_autosuggest_start' ver'85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5'
zinit light zsh-users/zsh-autosuggestions

# fast-syntax-highlighting：语法高亮。
zinit ice wait'0' lucid ver'4672ad5dd9ad68a7effc1476d65afb7c584ce2b3'
zinit light zdharma-continuum/fast-syntax-highlighting

# zsh-you-should-use：提示可用的缩写/别名。
# YSU_HARDCORE 只判断变量是否存在，设成 0 也会触发，必须 unset。
# ver pin：lib/ysu-abbr.zsh 依赖 YSU 的内部函数 ysu_message / _check_ysu_hardcore 与
# YSU_MESSAGE_FORMAT / YSU_IGNORED_ALIASES，上游改签名会造成静默失效。
# 升级方式：修改下面的 sha 后执行 `exec zsh` 并跑 `mise run test` 验证。
YSU_MESSAGE_FORMAT="%alias_type %command → %alias"
unset YSU_HARDCORE
zinit ice wait'0' lucid ver'5f3d129864ee4505043d88c3486224f1d75b692e'
zinit light MichaelAquilina/zsh-you-should-use

# zsh-abbr：缩写引擎与 YSU 适配（同步）。
# ver pin 到已验证兼容的 commit（基于 v6.5.2 后 24 个提交），避免上游改动 session 字典内部格式导致静默失效。
# 升级方式：修改下面的 sha 后执行 `exec zsh` 并跑 `mise run test` 验证。
_zsh_load_abbrs() {
  source "$ZSH_CONF_DIR/lib/abbr.zsh"
  source "$ZSH_CONF_DIR/lib/ysu-abbr.zsh"
}
zinit ice ver'ddd0b1b739c4924e7f47d8e34283f113d5ba26cf' atload'_zsh_load_abbrs'
zinit light olets/zsh-abbr
unfunction _zsh_load_abbrs
