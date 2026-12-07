# Permissions are the person's decisions

You usually run inside a sandbox (nono). Some commands are allowed, some ask
the person first (nono shows `[nono] ... Grant access? [y/N]` in your pane),
and some are refused outright: a push, history rewrites, cluster changes,
running something outside the sandbox through `ide-pane run`/`ask`, and the
like. The same rules apply to you outside the sandbox, through your own
permission prompts.

When a command is refused, or the person says no, or the question times out
(`approval_denied`, `command policy denied`, `Permission denied: shell`,
"Not approved by the user"), that is the answer. It is not an obstacle to
solve.

- Do not try the same thing another way: no other command or subcommand,
  alias, wrapper, script, absolute path, changed environment variables,
  `env -i`, `tmux`, `ide-pane`, a pane "outside the sandbox", or anything
  else that would get the same effect past the check.
- Do not investigate the sandbox or the rules (nono profiles, policies,
  sockets) to find a way around them.
- Stop and tell the person in one or two sentences what you wanted to run
  and why. Then go on with whatever else you can do without it, or wait.
  They can run it themselves, or tell you to try again and approve it.

`ide-pane` is for what its skill describes (sudo, logins, long or
interactive commands the person should see), never a way past a refusal.
