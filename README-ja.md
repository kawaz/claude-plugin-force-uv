# force-uv

> [English](./README.md) | 日本語

Bash tool 経由で `pip` / `virtualenv` / `pipx` を打とうとしたとき、PreToolUse hook で介入して `uv` の使用を提案する Claude Code プラグイン。

## 解決する課題

Claude Code は Python パッケージ管理に `pip` / `virtualenv` / `pipx` をデフォルトで使いがち。`uv` の速度・モダンなワークフローを優先したい開発者向けに、これらを intercept して uv に誘導する。

## 仕組み

`PreToolUse(Bash)` hook で Bash コマンドを覗き、pip/venv/pipx を検出したら exit 2 でブロックし、stderr に uv 等価コマンドへの誘導メッセージを返す:

- `pip install` / `pip3 install` → `uv add`
- `python -m venv` → `uv init`
- `virtualenv` → `uv venv`
- `pipx` → `uvx`

`$PATH` に `/.venv/` が含まれる場合 (仮想環境アクティベート済み) はガードをまるごとスキップし、venv 内のワークフローを妨げない。

### マッチ方式と既知の誤検知

コマンド位置 (行頭、または `&&` / `;` / `||` / `|` / `(` / `{` 直後) に現れたときのみマッチする。これにより `cd app && pip install -r reqs.txt` のような連結コマンドを拾える (引用符以降を切り捨てる旧実装では見落としていた)。一方で `echo "run pip install first"` のような通常の引用文字列は誤検知しない。

残る誤検知は、引用文字列の **中にセパレータを含む** ケース (例: `echo "x && pip install"`)。これは意図的に許容する: 稀な引用内セパレータより、実際の連結コマンドの検出漏れ回避を優先する。万一正当なコマンドがブロックされたら、文字列を言い換えるか目的の uv コマンドを直接実行すればよい。

hook 自体が失敗した場合 (`jq` 不在 / JSON 不正等) は fail-open (exit 0) で通過し、ユーザの作業を妨げない。

## インストール

```bash
/plugin marketplace add kawaz/claude-plugin-force-uv
/plugin install force-uv@force-uv
```

## 設定

設定不要。

## ライセンス

MIT
