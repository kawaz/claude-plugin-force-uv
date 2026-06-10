#!/usr/bin/env bash
# force-uv.sh をドライランで検証。JSON で食わせ、exit code を確認する。
# block (exit=2) / pass (exit=0) / fail-open (exit=0) + /.venv/ PATH 判定を網羅。

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOK="$REPO_ROOT/hooks/force-uv.sh"
export CLAUDE_PLUGIN_ROOT="$REPO_ROOT"

[ -x "$HOOK" ] || { echo "FAIL: $HOOK not found or not executable" >&2; exit 1; }

fail=0

# usage: assert_case <label> <expected_exit> <json_command> [PATH_override]
assert_case() {
  local label="$1"; shift
  local expected="$1"; shift
  local input="$1"; shift
  local path_override="${1-__keep__}"
  local actual
  if [ "$path_override" = "__keep__" ]; then
    actual=$(printf '%s' "$input" | "$HOOK" >/dev/null 2>&1; echo $?)
  else
    actual=$(printf '%s' "$input" | PATH="$path_override" "$HOOK" >/dev/null 2>&1; echo $?)
  fi
  actual=$(echo "$actual" | tail -1)
  if [ "$actual" = "$expected" ]; then
    printf 'PASS  %-55s (exit=%s)\n' "$label" "$actual"
  else
    printf 'FAIL  %-55s expected=%s actual=%s\n' "$label" "$expected" "$actual" >&2
    fail=$((fail+1))
  fi
}

# ---- block (exit=2): pip / venv / virtualenv / pipx ----
assert_case "pip install"                          2 '{"tool_input":{"command":"pip install requests"}}'
assert_case "pip3 install"                         2 '{"tool_input":{"command":"pip3 install requests"}}'
assert_case "pip install after && (連結検出)"      2 '{"tool_input":{"command":"cd app && pip install -r reqs.txt"}}'
assert_case "python -m venv"                        2 '{"tool_input":{"command":"python -m venv .venv"}}'
assert_case "python3 -m venv"                       2 '{"tool_input":{"command":"python3 -m venv env"}}'
assert_case "virtualenv"                            2 '{"tool_input":{"command":"virtualenv env"}}'
assert_case "pipx install"                          2 '{"tool_input":{"command":"pipx install black"}}'
assert_case "pipx after ; (連結検出)"               2 '{"tool_input":{"command":"echo hi; pipx run cowsay"}}'

# ---- pass (exit=0): uv / unrelated ----
assert_case "uv add"                                0 '{"tool_input":{"command":"uv add requests"}}'
assert_case "uvx black"                             0 '{"tool_input":{"command":"uvx black ."}}'
assert_case "pip --version (install でない)"        0 '{"tool_input":{"command":"pip --version"}}'
assert_case "python script.py (venv でない)"        0 '{"tool_input":{"command":"python script.py"}}'
assert_case "echo unrelated"                        0 '{"tool_input":{"command":"echo done"}}'

# ---- /.venv/ PATH 判定: アクティベート済みなら全 pass ----
assert_case "pip install with /.venv/ in PATH"      0 '{"tool_input":{"command":"pip install requests"}}' "/proj/.venv/bin:/usr/bin"
assert_case "virtualenv with /.venv/ in PATH"       0 '{"tool_input":{"command":"virtualenv env"}}'        "/proj/.venv/bin:/usr/bin"
assert_case "pip install WITHOUT /.venv/ in PATH"    2 '{"tool_input":{"command":"pip install requests"}}' "/usr/bin:/bin"

# ---- false positive 境界 ----
# 位置アンカー方式なので、引用文字列内でも先頭がセパレータ直後でなければ pass する。
assert_case "引用文字列内 pip (mid-string は pass)"  0 '{"tool_input":{"command":"echo \"run pip install first\""}}'
# ただし引用文字列内にセパレータ (&&/;/|) を含むと誤検知し得る (検出漏れ回避優先, README 明記)。
assert_case "引用内 separator+pip は誤検知 (許容)"   2 '{"tool_input":{"command":"echo \"x && pip install\""}}'

# ---- edge: empty / malformed input は fail-open (exit=0) ----
assert_case "empty stdin"                           0 ''
assert_case "no tool_input.command"                 0 '{"tool_input":{}}'
assert_case "malformed json (fail-open)"            0 '{not-json'

if [ "$fail" -gt 0 ]; then
  echo "" >&2
  echo "FAILED: $fail case(s)" >&2
  exit 1
fi

echo ""
echo "All cases passed."
