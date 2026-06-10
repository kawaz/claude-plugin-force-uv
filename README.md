# force-uv

> English | [日本語](./README-ja.md)

A Claude Code plugin that intercepts `pip` / `virtualenv` / `pipx` invocations from the Bash tool via a PreToolUse hook and suggests using `uv` instead.

## Problem it solves

Claude Code often defaults to `pip`, `virtualenv`, or `pipx` for Python package management. If you prefer `uv` for its speed and modern workflow, this plugin nudges Claude towards uv-equivalent commands.

## How it works

The `PreToolUse(Bash)` hook inspects the command and blocks it (exit 2 + a stderr message suggesting the uv-equivalent) when a pip/venv/pipx command is detected:

- `pip install` / `pip3 install` → `uv add`
- `python -m venv` → `uv init`
- `virtualenv` → `uv venv`
- `pipx` → `uvx`

When `$PATH` contains `/.venv/` (an activated virtual environment), the guard is skipped entirely so in-venv workflows are not disturbed.

### Matching strategy and known false positives

The hook only matches at a command position — line start or right after a separator (`&&`, `;`, `||`, `|`, `(`, `{`). This catches chained commands such as `cd app && pip install -r reqs.txt` that an earlier quote-stripping approach missed, while keeping ordinary quoted text like `echo "run pip install first"` from triggering.

The remaining false positive is a separator **inside** a quoted string, e.g. `echo "x && pip install"`, which still trips the guard. This is accepted on purpose: avoiding missed detections of real chained commands is prioritized over these rare quoted-separator cases. If it ever blocks something legitimate, rephrase the string or run the intended uv command directly.

If the hook itself fails (e.g. `jq` missing or malformed input), it fails open (exit 0) and never blocks your work.

## Installation

```bash
/plugin marketplace add kawaz/claude-plugin-force-uv
/plugin install force-uv@force-uv
```

## Configuration

No configuration required.

## License

MIT
