#!/usr/bin/env bash
#
# install.sh — wire the task environment into your system.
#
#   - symlinks the bin/ scripts into ~/bin (or $PREFIX)
#   - copies the tmuxinator templates into ~/.config/tmuxinator/
#   - appends the tmux.conf snippet (if not already present)
#   - prints next steps for the Claude Code hooks + Jira creds
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PREFIX:-$HOME/bin}"
TMUXINATOR_DIR="$HOME/.config/tmuxinator"

echo "Installing task environment from $HERE"
echo

# 1. bin scripts
mkdir -p "$PREFIX"
for f in task-start task-done scratch scratch-done task-status task-focus; do
  chmod +x "$HERE/bin/$f"
  ln -sf "$HERE/bin/$f" "$PREFIX/$f"
  echo "  linked $PREFIX/$f"
done

# 2. tmuxinator templates
mkdir -p "$TMUXINATOR_DIR"
cp "$HERE/tmuxinator/task.yml"    "$TMUXINATOR_DIR/task.yml"
cp "$HERE/tmuxinator/scratch.yml" "$TMUXINATOR_DIR/scratch.yml"
echo "  installed tmuxinator templates → $TMUXINATOR_DIR"

# 3. tmux.conf snippet (idempotent)
if [ -f "$HOME/.tmux.conf" ] && grep -q "parallel-task workflow" "$HOME/.tmux.conf"; then
  echo "  tmux.conf snippet already present — skipped"
else
  echo "" >> "$HOME/.tmux.conf"
  cat "$HERE/tmux.conf.snippet" >> "$HOME/.tmux.conf"
  echo "  appended tmux.conf snippet → ~/.tmux.conf"
fi

echo
echo "── manual steps ─────────────────────────────────────────────"
echo "1. Ensure ~/bin is on your PATH:  export PATH=\"\$HOME/bin:\$PATH\""
echo "2. brew install tmuxinator terminal-notifier gh"
echo "3. Claude Code hooks: merge claude-hooks/settings.json into"
echo "   ~/.claude/settings.json (global) or your repo's .claude/settings.json"
echo "4. Connect the Atlassian MCP in Claude Code so CC can fetch tickets."
echo "   Optionally set your site if it isn't charterup.atlassian.net:"
echo "     export JIRA_SITE=yourcompany.atlassian.net"
echo "5. Adjust config env vars if your paths differ:"
echo "     TASK_REPO_ROOT      (default: auto-detected from your current git repo)"
echo "     TASK_WORKTREE_DIR   (default ~/code/worktrees, namespaced by repo)"
echo "     TASK_DEV_CMD        (default 'npm run start')"
echo "     TASK_CODE_DIRS      (dirs searched when you pass --repo/--dir NAME;"
echo "                          default '\$HOME/Desktop/cup \$HOME/code \$HOME/src \$HOME')"
echo "6. Reload tmux config:  tmux source-file ~/.tmux.conf"
echo "─────────────────────────────────────────────────────────────"
