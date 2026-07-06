# Parallel Task Environment

tmux-as-hub setup for running multiple Claude Code tasks in parallel across git
worktrees, from Jira ticket to merged PR — without clobbering, port confusion, or
losing your place when an on-call ping pulls you away.

## The model

- **One terminal, tmux is the hub.** One tmux *session* per task. `Ctrl-b s`
  is your task switcher; `tmux ls` / `task-status` is your task list.
- **One session = one worktree = one deterministic port.** Everything about a
  task derives from its ticket number, so ticket, code, server, and PR all line up.
- **Four panes per session, all visible on attach:** Claude Code (large, left) +
  dev server + ticket reference (link) + git/gh shell. You see server state and
  the ticket link the instant you switch in — no pane hopping.
- **Claude Code runs in auto mode** and starts immediately: it fetches the ticket
  itself via the Atlassian MCP (no files written to disk), plus any guidance you
  pass at spawn.
- **Parking = switching away.** Sessions persist; notification hooks fire native
  macOS banners titled with the ticket when CC needs you or finishes. **Click a
  banner (or its "Show" button) to jump to the session that raised it** — it
  switches tmux to that session and brings the host app (Terminal / iTerm /
  Cursor) forward, so you land where the work is regardless of where you were.

## Commands

| Command | What it does |
|---|---|
| `task-start [--repo NAME\|PATH] [--dry-run] TICKET [guidance...]` | Worktree + 4-pane session + CC auto. CC fetches the ticket via the Atlassian MCP; optional guidance is passed into CC's launch prompt. `--repo` targets a repo by name (looked up under `TASK_CODE_DIRS`) or path so you can launch from anywhere; `--dry-run` previews the plan without creating anything. |
| `task-done TICKET` | Kills session (frees port), removes worktree + branch. Run after merge. |
| `scratch NAME [--wt] [--dir NAME\|PATH] [--dry-run] [desc...]` | Ticketless session for side projects / investigations. `--wt` makes a worktree; `--dir` runs in an existing dir — given a bare name it's looked up under `TASK_CODE_DIRS` (same as `--repo`), or pass a path; default runs in the current repo. `--dry-run` previews without creating anything. Description (if any) is passed to CC's prompt. Port from reserved 3900–3999 band. |
| `scratch-done NAME` | Tears down a scratch session (+ its worktree if it made one). |
| `task-status` | One-screen table: every live session, its port, whether the server is UP, and the URL. |

## Port scheme

- Tickets: `3000 + (ticket_number + repo_offset) % 900` → band **3000–3899**.
  The per-repo offset means the *same* ticket number in different repos gets
  distinct ports (so `charterup` PROJ-1234 and `widget` PROJ-1234 don't clash).
- Scratch: `3900 + (hash(name) % 100)` → band **3900–3999**, never collides
  with tickets.

## Multi-repo behavior

By default `task-start` / `scratch` operate on **whatever git repo your shell is
currently in** — `cd` into the repo, then run the command. To launch from
anywhere, pass **`--repo NAME`** (matched as a direct child of the dirs in
`TASK_CODE_DIRS`, default `~/Desktop/cup ~/code ~/src ~`) or **`--repo PATH`**:

```bash
task-start SB-1234 --repo coachrail-ci        # from any directory
```

`TASK_REPO_ROOT` still force-overrides via env if you prefer. Repo resolution
always returns the repo's **primary** worktree, so pointing at — or standing in —
a linked worktree resolves to the main repo, never a misnamed one. Everything is
namespaced by repo so nothing collides across your repos:

- Worktrees live at `~/code/worktrees/<repo>/<ticket>` — browse the dir and you
  see which repo each task belongs to.
- Sessions are named `<repo>-<TICKET>` (e.g. `charterup-PROJ-1234`), so tmux
  never confuses same-numbered tickets from different repos.
- Ports are repo-offset as above.

`task-done` resolves the main repo the same robust way, so run it from anywhere —
even from inside the ticket's own worktree. (`scratch-done` keys off the current
repo.)

## Daily flow

```bash
# spawn three tasks; each drops you in, verify server is UP, move on
task-start CHARTERUP-1234 "backend events first; widget shares schema via flowType"
task-start CHARTERUP-1240
scratch dlq-triage-poc --wt "prototype the Haiku WARN classifier"

# switch between them
Ctrl-b s            # visual session picker
Ctrl-b Tab          # next session

# check everything at a glance
task-status

# when CC pings you (banner titled with the ticket), switch in, review:
code -n .                                    # pop IDE on this worktree
git add -p && git commit
git push -u origin "$(git branch --show-current)"
gh pr create --fill --web

# after merge
task-done CHARTERUP-1234
```

## Install

```bash
./install.sh
```

Then complete the manual steps it prints (PATH, `brew install tmuxinator
terminal-notifier gh`, Claude Code hooks, the Atlassian MCP connection, config env vars).

## Config (env vars, override in your shell rc)

| Var | Default | Meaning |
|---|---|---|
| `TASK_REPO_ROOT` | auto-detected from your current dir | repo to fork worktrees from; override to force a specific repo |
| `TASK_WORKTREE_DIR` | `~/code/worktrees` | where namespaced worktrees live (`<dir>/<repo>/<ticket>`) |
| `TASK_CODE_DIRS` | `~/Desktop/cup ~/code ~/src ~` | dirs searched (direct children) to resolve a bare NAME passed to `--repo` / `--dir` |
| `TASK_BASE_BRANCH` | `origin/main` | branch new work forks from |
| `TASK_DEV_CMD` | `npm run start` | how a dev server starts |
| `JIRA_SITE` | `charterup.atlassian.net` | site CC is told to fetch the ticket from |
| `TASK_TERM_BUNDLE` | `$__CFBundleIdentifier` (auto) | bundle id the banner click activates; set it (e.g. `com.googlecode.iterm2`) if you attach from a different terminal than the one that launched the tmux server |

## Things to verify against your setup

- **CC auto-mode flag.** Templates use `--permission-mode auto`. Worktree isolation
  keeps the blast radius to one throwaway branch, which is what makes running CC
  unattended defensible here. Flag names have churned across Claude Code versions;
  if it errors on launch, check `claude --help` for the current spelling.
- **Hook event names.** `Notification` / `Stop` are the current shape; confirm via
  Claude Code's `/hooks` if a banner doesn't fire.
- **Click-to-focus.** The banners' click action runs `bin/task-focus` (installed
  alongside the other scripts). It's referenced by absolute path because macOS
  relaunches terminal-notifier with a minimal PATH on click. For the "Show" button
  to appear, terminal-notifier's alert style must be **Alerts** (not Banners) in
  System Settings ▸ Notifications ▸ terminal-notifier — but clicking the banner
  body works either way. Inside tmux, `task-focus` activates whichever app started
  the tmux server (via `$__CFBundleIdentifier`); if you attach from a *different*
  terminal than the one that launched the server, set that app explicitly.
- **Atlassian MCP must be connected** in Claude Code, or CC can't fetch the ticket
  and will start with only the ticket number (and any guidance you passed). The
  launch prompt names the site from `JIRA_SITE`; make sure it matches the site your
  MCP is authorized against.
- **Memory with 4 servers.** Fine for Vue on your 48GB M4. If you ever run the full
  ~8 microservices per worktree, split servers out to a lazy `task-serve` you run only
  on the active task rather than auto-starting all four.
