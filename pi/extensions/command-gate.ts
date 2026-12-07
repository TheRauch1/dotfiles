/**
 * Command gate: pi's side of the agents' command rules.
 *
 * The rules are agents/command-rules.json (format and semantics there), as
 * home-manager writes them with the machine's additions to
 * ~/.config/agents/command-rules.json (or $AGENT_COMMAND_RULES). Per command
 * a default and argument lists: allow at the start of the arguments, ask and
 * deny anywhere in them; the strictest match wins.
 *
 * Pi checks every simple command of a compound line (`a && b | c`, `$(...)`,
 * `bash -c '...'`) on its own, wherever the command appears in it (after
 * `sudo`, `VAR=x`, as /path/to/cmd; only at the start can `allow` apply); the
 * strictest result applies. With no UI (print/json/rpc mode) a command that
 * would ask is blocked instead.
 *
 * Pi runs nested calls (codemode scripts, ctx.executeTool) through the same
 * tool_call handlers, so this covers them too. It is a guard rail, not a
 * sandbox: a determined command (variables, scripts on disk) gets past it.
 * A rules file that is missing or doesn't parse blocks every command, so a
 * broken policy never loosens anything.
 *
 * Off when AGENT_COMMAND_GATE=nono: the agent runs in nono (the dotfiles'
 * agent-run) and the machine's agent-site profile asks for the same commands
 * in nono's command policies, past shell tricks pi's gate can't see.
 */
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export type Approval = "allow" | "ask" | "deny";
export type CommandRules = { default?: Approval; allow?: string[][]; ask?: string[][]; deny?: string[][] };
export type Rules = Record<string, CommandRules>;
export type Verdict = { approval: Approval; command: string; rule: string };

const APPROVALS: Approval[] = ["allow", "ask", "deny"];
const rank: Record<Approval, number> = { allow: 0, ask: 1, deny: 2 };

export const RULES_FILE = join(homedir(), ".config", "agents", "command-rules.json");

/** The rules from `file`. Throws on a missing or malformed file. */
export function loadRules(file = process.env.AGENT_COMMAND_RULES || RULES_FILE): Rules {
  let parsed: unknown;
  try {
    parsed = JSON.parse(readFileSync(file, "utf8"));
  } catch (err) {
    throw new Error(`${file}: ${(err as Error).message}`);
  }
  const commands = (parsed as { commands?: unknown })?.commands;
  if (!commands || typeof commands !== "object") throw new Error(`${file}: expected {"commands": {...}}`);
  const seqs = (v: unknown) => v === undefined || (Array.isArray(v) && v.every((s) => Array.isArray(s) && s.length > 0 && s.every((w) => typeof w === "string")));
  for (const [name, r] of Object.entries(commands as Record<string, CommandRules>)) {
    const ok = r && typeof r === "object" && (r.default === undefined || APPROVALS.includes(r.default)) && seqs(r.allow) && seqs(r.ask) && seqs(r.deny);
    if (!ok) throw new Error(`${file}: bad rules for ${name} (default allow|ask|deny; allow/ask/deny: lists of argument lists)`);
  }
  return commands as Rules;
}

const startsWith = (args: string[], seq: string[]) => seq.every((w, i) => args[i] === w);
const contains = (args: string[], seq: string[]) => args.some((_, i) => startsWith(args.slice(i), seq));

/** The verdict for one simple command (its words). */
export function judge(words: string[], rules: Rules): Verdict {
  const command = words.join(" ");
  let worst: Verdict = { approval: "allow", command, rule: "no rule" };
  words.forEach((word, i) => {
    const name = word.split("/").pop() ?? "";
    const r = Object.hasOwn(rules, name) ? rules[name] : undefined;
    if (!r) return;
    const args = words.slice(i + 1);
    const hit = (list: string[][] | undefined, match: typeof contains) => list?.find((seq) => match(args, seq));
    let v: Verdict;
    const deny = hit(r.deny, contains);
    const ask = deny ? undefined : hit(r.ask, contains);
    const allow = deny || ask || i !== 0 ? undefined : hit(r.allow, startsWith);
    if (deny) v = { approval: "deny", command, rule: `${name}: deny [${deny.join(" ")}]` };
    else if (ask) v = { approval: "ask", command, rule: `${name}: ask [${ask.join(" ")}]` };
    else if (allow) v = { approval: "allow", command, rule: `${name}: allow [${allow.join(" ")}]` };
    else v = { approval: r.default ?? "allow", command, rule: `${name}: default` };
    if (rank[v.approval] > rank[worst.approval]) worst = v;
  });
  return worst;
}

/**
 * Split a shell line into simple commands, as word lists with quotes removed.
 * Splits on ; & | newlines ( ) and backticks, and pulls `$(...)` out of
 * double quotes too, since bash runs those. Redirections (`> file`,
 * `2>&1`) are dropped. Arguments of `bash -c`, `sh -c` and `eval` are split
 * again as commands of their own.
 */
export function simpleCommands(line: string, depth = 0): string[][] {
  const out: string[][] = [];
  let words: string[] = [];
  let word = "";
  let inWord = false;
  let quote: "'" | '"' | null = null;
  let skipNextWord = false; // the target of a redirection

  const endWord = () => {
    if (inWord) {
      if (skipNextWord) skipNextWord = false;
      else words.push(word);
    }
    word = "";
    inWord = false;
  };
  const endCommand = () => {
    endWord();
    if (words.length) out.push(words);
    words = [];
  };

  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (quote === "'") {
      if (c === "'") quote = null;
      else word += c;
      continue;
    }
    if (quote === '"') {
      if (c === '"') quote = null;
      else if (c === "\\" && i + 1 < line.length) word += line[++i];
      else if (c === "`" || (c === "$" && line[i + 1] === "(")) {
        // Command substitution inside double quotes: a command of its own.
        const close = c === "`" ? "`" : ")";
        const start = c === "`" ? i + 1 : i + 2;
        const end = line.indexOf(close, start);
        const inner = line.slice(start, end === -1 ? undefined : end);
        out.push(...simpleCommands(inner, depth + 1));
        i = end === -1 ? line.length : end;
      } else word += c;
      continue;
    }
    if (c === "'" || c === '"') {
      quote = c;
      inWord = true;
    } else if (c === "\\" && i + 1 < line.length) {
      const next = line[++i];
      if (next !== "\n") {
        word += next;
        inWord = true;
      }
    } else if (c === " " || c === "\t") {
      endWord();
    } else if (";&|()`\n\r".includes(c) || (c === "$" && line[i + 1] === "(")) {
      endCommand();
    } else if (c === "<" || c === ">") {
      // Redirection: drop the operator (with any fd number) and its target.
      if (inWord && /^\d*$/.test(word)) {
        word = "";
        inWord = false;
      } else endWord();
      while (line[i + 1] === ">" || line[i + 1] === "<" || line[i + 1] === "|") i++;
      if (line[i + 1] === "&") {
        i++;
        while (/[\d-]/.test(line[i + 1] ?? "")) i++; // >&2, 2>&-
      } else skipNextWord = true;
    } else {
      word += c;
      inWord = true;
    }
  }
  endCommand();

  if (depth > 4) return out;
  const nested: string[][] = [];
  for (const cmd of out) {
    const prog = cmd[0]?.split("/").pop();
    if (prog && ["bash", "sh", "zsh", "dash"].includes(prog)) {
      const c = cmd.findIndex((w, j) => j > 0 && /^-[a-z]*c[a-z]*$/.test(w));
      if (c !== -1 && cmd[c + 1] !== undefined) nested.push(...simpleCommands(cmd[c + 1], depth + 1));
    } else if (prog === "eval" && cmd.length > 1) {
      nested.push(...simpleCommands(cmd.slice(1).join(" "), depth + 1));
    }
  }
  return [...out, ...nested];
}

/** The strictest verdict over every simple command in `line`. */
export function decide(line: string, rules: Rules): Verdict {
  let worst: Verdict = { approval: "allow", command: line, rule: "no rule" };
  for (const words of simpleCommands(line)) {
    const v = judge(words, rules);
    if (rank[v.approval] > rank[worst.approval]) worst = v;
  }
  return worst;
}

export default function (pi: ExtensionAPI) {
  // In nono with command policies (a machine's agent-site profile sets this),
  // nono itself asks for these commands; a second prompt here would repeat it.
  if (process.env.AGENT_COMMAND_GATE === "nono") return;
  let rules: Rules = {};
  let broken: string | undefined;
  try {
    rules = loadRules();
  } catch (err) {
    broken = (err as Error).message;
  }

  pi.on("session_start", async (_event, ctx) => {
    if (broken) ctx.ui.notify(`Command gate: every bash command is blocked. ${broken}`, "error");
  });

  pi.on("tool_call", async (event, ctx) => {
    if (event.toolName !== "bash") return undefined;
    const line = (event.input as { command?: unknown }).command;
    if (typeof line !== "string" || !line.trim()) return undefined;
    if (broken) return { block: true, reason: `The command rules are broken, fix them and /reload: ${broken}` };

    const { approval, command, rule } = decide(line, rules);
    if (approval === "allow") return undefined;
    if (approval === "deny") {
      return { block: true, reason: `Blocked by the command rules (${rule}): ${command}` };
    }
    if (!ctx.hasUI) {
      return { block: true, reason: `Needs approval, and there is no UI to ask (${rule}): ${command}` };
    }
    const ok = await ctx.ui.confirm(
      "Run this command?",
      [line, "", `Asks because of: ${command}`, `Rule: ${rule}`].join("\n"),
    );
    if (!ok) return { block: true, reason: `Not approved by the user: ${command}` };
    return undefined;
  });
}
