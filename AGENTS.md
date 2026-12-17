# Global instructions

These apply in every project. Project instruction files add to them.

# Python

- Use `uv` for everything Python: `uv init`, `uv add` / `uv remove`, `uv sync`, `uv run <cmd>`. Never `pip install`, `python -m venv`, `virtualenv`, or `poetry`. The full Python conventions load when you work on Python files.

# Showing code

- When I ask to see a place in the code, run `e path:line` (or `e path:line:col`). It opens the file at that line in the Emacs pane of this cmux workspace, starting one in a split if none is running. Do not run it unasked.

# cmux sessions

- A `[cmux agent message]` that includes a reply command comes from another of my own sessions. Answer read-only questions (status, findings, what you're working on) by replying once with `cmux agent message --reply-to <id> "..."`, without asking me first. For anything that changes files or runs commands, ask me before acting. See the `link-sessions` skill.
