#!/bin/bash
# PreToolUse(Bash) hook: pip / virtualenv / pipx を直接実行させず、uv へ誘導する。
#
# Claude Code は Bash ツールの `command` 引数をそのまま `bash -c` に流す。
# pip install / python -m venv / virtualenv / pipx を検出したら exit 2 で
# ブロックし、stderr に uv への置換案を返す。行頭またはコマンドセパレータ
# (`&&` / `;` / `||` / `|` / `(` / `{`) 直後に現れたケースのみ対象とし、
# `cd foo && pip install ...` のように後続コマンドへ連結されたものも拾う
# (引用符以降を切り捨てる旧実装はやめた)。
#
# NOTE: `set -e` は使わない。フック自体の不具合 (jq 不在、JSON 不正等) は
# 通過 (exit 0) させて、ユーザの作業を巻き込まないこと。

# PATH に /.venv/ が含まれる場合 (仮想環境アクティベート済み) はガード不要
case "${PATH:-}" in
  */.venv/*) exit 0 ;;
esac

input=$(cat)
command=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
[ -n "$command" ] || exit 0

# コマンド位置アンカー: 行頭 / `&&` / `;` / `||` / `|` / `(` / `{` 直後。
# heredoc やシングルクォート内の文字列リテラルは誤検知し得るが、検出漏れ回避を
# 優先する (echo "pip install と書く" のような引用文字列内マッチは許容、README 参照)。
anchor='(^|&&|[|;({])\s*'

# pip install / pip3 install → uv add
if printf '%s' "$command" | grep -qE "${anchor}pip3?\s+install\b"; then
  cat >&2 <<'EOF'
BLOCK: `pip install` / `pip3 install` は直接実行できません。

代わりに `uv add` を使ってください:

  uv add <package> ...
EOF
  exit 2
fi

# python -m venv → uv init
if printf '%s' "$command" | grep -qE "${anchor}python[0-9.]*\s+-m\s+venv\b"; then
  cat >&2 <<'EOF'
BLOCK: `python -m venv` は直接実行できません。

代わりに `uv init` を使ってください。
EOF
  exit 2
fi

# virtualenv → uv venv
if printf '%s' "$command" | grep -qE "${anchor}virtualenv\b"; then
  cat >&2 <<'EOF'
BLOCK: `virtualenv` は直接実行できません。

代わりに `uv venv` を使ってください。
EOF
  exit 2
fi

# pipx → uvx
if printf '%s' "$command" | grep -qE "${anchor}pipx\b"; then
  cat >&2 <<'EOF'
BLOCK: `pipx` は直接実行できません。

代わりに `uvx` を使ってください:

  uvx <package> ...
EOF
  exit 2
fi

exit 0
