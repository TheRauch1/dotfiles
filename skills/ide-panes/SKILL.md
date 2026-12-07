---
name: ide-panes
description: Run commands in a tmux pane the person can see, with `ide-pane`, when working inside the `ide` cockpit (or any tmux session). Use it for anything that needs sudo, a password, a passphrase, a login or another answer from the person (never try to supply or ask for a password yourself), and for long or noisy commands such as builds, `nixos-rebuild`/`home-manager switch`, big test suites, installs, dev servers and watchers. Check with `[ -n "$TMUX" ]` first.
---

# Panes in the ide

The person works in `ide`: tmux with a tab per project, Neovim on the left
and you, the agent, in a pane on the right. `ide-pane` (on PATH, also
`~/.local/bin/ide-pane`) opens a new pane under both for a command. The
person watches it live and can type into it. You get its output and exit
code back, and your own tool call doesn't hang on the command.

First check that you are in tmux: `[ -n "$TMUX" ] && echo yes`. If you
aren't (over plain SSH, or in CI),
`ide-pane` exits with status 2. Then run the command yourself, or ask the
person to run it if it needs them.

## When to use which

| Situation | Do |
|---|---|
| Needs **sudo**, a password, an SSH or GPG passphrase, `gh auth login`, 2FA, or an interactive prompt or confirmation | `ide-pane ask '<command>'` |
| Long or noisy: builds, `nix build`, `nixos-rebuild`, `home-manager switch`, full test suites, installs, image builds, migrations | `ide-pane run '<command>'`, then `ide-pane wait <id>` |
| Keeps running: dev servers, watchers, `tail -f`, port-forwards | `ide-pane run --keep '<command>'`; check with `ide-pane tail <id>` |
| Quick commands (ls, grep, git status, a single test) | run them normally, not in a pane |

`run` turns into `ask` by itself when the command contains `sudo`.

## Commands

```bash
ide-pane run  [--name N] [--cwd DIR] [--keep] '<shell command>'  # prints "<id>: started…"
ide-pane ask  [--name N] [--cwd DIR] '<shell command>'           # needs the person
ide-pane wait <id> [--timeout SEC]   # default 100 s; prints the last 40 lines and "── exit N"
ide-pane tail <id> [LINES]           # output so far, no waiting
ide-pane list                        # recent panes: running / exit N / closed
ide-pane close <id>                  # stop it and close its pane
```

The command is one shell string, run by `bash -c` in the given directory
(default: yours), so `&&`, pipes and env assignments work. Quote it in
single quotes.

`wait` exits with the command's own exit code, so treat it like having run
the command. There are two special codes:
- **124**: still running when the timeout ran out. Call `wait` again (or
  `tail` it). Keep `--timeout` under your tool call's limit (Claude Code:
  120 s by default), so the default of 100 is safe.
- **125**: the pane was closed before the command finished, usually by the
  person. **130**: stopped with `close`.

## Asking the person (`ask`)

`ask` focuses the new pane, shows a message, and sets the project's tab to
`!` until the command ends. The person then types the password or answer
into the pane, not into the chat with you.

1. Tell the person in one line what you need and why, e.g. "I need sudo to
   switch the system config: answer the password prompt in the pane below."
2. `ide-pane ask 'sudo nixos-rebuild switch --flake .#nixos'`
3. `ide-pane wait <id>` again and again until you get an exit code (they
   may take a while; 124 just means not yet).

Never ask for a password in the chat. Never pipe one into `sudo -S`, put it
in a file, or work around a prompt with `yes |`. If they close the pane
(125), take it as a no and ask what they want instead.

## In the sandbox

Inside the agents' sandbox (nono), a pane runs outside it. So `run` and
`ask` first ask the person (`[nono] ... Grant access? [y/N]` in your own
pane); `wait`, `tail`, `list` and `close` don't. A "no" there, or a command
the sandbox refused before, is the person's decision: never use a pane to
run what was refused or declined. Say what you wanted to run and why, and
leave it to them.

## Etiquette

- Open one pane at a time, and close or let finish the ones you no longer
  need. A pane that succeeds closes itself. A failed one stays open so the
  person can read it, until they press Enter or you run `ide-pane close`.
- Give a long-lived pane a `--name`; it becomes the pane's title.
- Read results with `wait` or `tail`, not by asking the person what the
  pane shows.
- Don't open panes in a loop. Don't poll faster than `wait` already does.
- Output comes back without colours or redraw codes. Passwords typed at a
  prompt are not echoed, so they never end up in the log.
- Logs live in `~/.local/state/cockpit-ide/panes/<id>/log` and are cleared
  after a week.

## Example

```bash
$ ide-pane run --name build 'nix build .#nixosConfigurations.nixos.config.system.build.toplevel'
build-142530: started in a pane.
$ ide-pane wait build-142530
… last 40 lines …
── still running after 100s: ide-pane wait build-142530 again
$ ide-pane wait build-142530
… last 40 lines …
── exit 0
```
