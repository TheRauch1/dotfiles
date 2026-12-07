// Run: node tests/pi/test_command_gate.ts   (Node 23.6+ runs TypeScript directly)
// The pi gate against this repo's agents/command-rules.json.
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { decide, loadRules, type Approval, type Rules } from "../../pi/extensions/command-gate.ts";

const repo = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const RULES = loadRules(join(repo, "agents", "command-rules.json"));

const cases: [string, Approval][] = [
  // kubectl (gated like oc here; overlays can deny it, see below)
  ["kubectl get pods", "allow"],
  ["kubectl logs -f deploy/x | grep err", "allow"],
  ["kubectl config current-context", "allow"],
  ["kubectl delete ns x", "ask"],
  ["KUBECONFIG=x kubectl get pods", "ask"],
  ["/usr/local/bin/kubectl delete ns x", "ask"],
  ["cd /tmp && kubectl apply -f x.yaml", "ask"],
  ["bash -c 'kubectl scale deploy/x --replicas=0'", "ask"],
  ["echo $(kubectl exec x -- cat /etc/passwd)", "ask"],
  ["git status; kubectl edit cm x", "ask"],

  // oc
  ["oc get pods", "allow"],
  ["oc get pods -o yaml | grep image", "allow"],
  ["oc describe deploy/x", "allow"],
  ["oc logs -f pod/x --tail=50", "allow"],
  ["oc whoami", "allow"],
  ["oc project my-ns", "allow"],
  ["oc delete pod x", "ask"],
  ["oc apply -f x.yaml", "ask"],
  ["oc rsh pod/x", "ask"],
  ["oc -n foo get pods", "ask"],
  ["oc get pods && oc delete pod x", "ask"],
  ["sudo oc adm drain node1", "ask"],
  ["sh -c \"oc scale --replicas=0 deploy/x\"", "ask"],
  ["ocrmypdf in.pdf out.pdf", "allow"],

  // git: allowed
  ["git status", "allow"],
  ["git log --oneline -20", "allow"],
  ["git diff HEAD~1 > /tmp/d.patch", "allow"],
  ["git add -A && git commit -m 'reset the thing'", "allow"],
  ["git commit -m \"push it\"", "allow"],
  ["git stash", "allow"],
  ["git stash list", "allow"],
  ["git worktree add ../wt feature", "allow"],
  ["git log 2>&1 | head", "allow"],
  ["git fetch origin", "allow"],

  // git: asks
  ["git push", "ask"],
  ["git push --force origin main", "ask"],
  ["git -C repo push", "ask"],
  ["git commit --amend --no-edit", "ask"],
  ["git reset --hard HEAD~1", "ask"],
  ["git rebase -i main", "ask"],
  ["git checkout -- file", "ask"],
  ["git restore .", "ask"],
  ["git clean -fdx", "ask"],
  ["git rm file", "ask"],
  ["git stash pop", "ask"],
  ["git stash drop", "ask"],
  ["git branch -D feature", "ask"],
  ["git tag -d v1", "ask"],
  ["git status && git push", "ask"],
  ["git commit -m \"$(git push)\"", "ask"],
  ["eval 'git reset --hard'", "ask"],

  // other
  ["ls -la", "allow"],
  ["npm test", "allow"],
];

let failed = 0;
let total = 0;
function check(name: string, ok: boolean, detail = "") {
  total++;
  if (!ok) {
    failed++;
    console.log(`FAIL  ${name}${detail ? `\n      ${detail}` : ""}`);
  }
}
function run(list: [string, Approval][], rules: Rules = RULES) {
  for (const [cmd, want] of list) {
    const got = decide(cmd, rules);
    check(cmd, got.approval === want, `want ${want}, got ${got.approval} (${got.rule} on "${got.command}")`);
  }
}
run(cases);

// A machine's entry replaces this repo's for that command (home.nix merges
// them so): kubectl denied, docker push asks, the rest unchanged.
run(
  [
    ["kubectl get pods", "deny"],
    ["cd x && kubectl delete ns y", "deny"],
    ["docker push registry/x:tag", "ask"],
    ["docker image push registry/x:tag", "ask"],
    ["docker build -t x .", "allow"],
    ["oc get pods", "allow"],
    ["oc delete pod x", "ask"],
    ["git push", "ask"],
  ],
  { ...RULES, kubectl: { default: "deny" }, docker: { default: "allow", ask: [["push"], ["image", "push"]] } },
);

// The loader: a missing or malformed file throws (the gate then blocks all).
const dir = mkdtempSync(join(tmpdir(), "command-rules-"));
const throws = (name: string, content?: string) => {
  const file = join(dir, name);
  if (content !== undefined) writeFileSync(file, content);
  let threw = false;
  try {
    loadRules(file);
  } catch {
    threw = true;
  }
  check(`${name} throws`, threw);
};
throws("missing.json");
throws("not-json.json", "{");
throws("no-commands.json", '{"rules": []}');
throws("bad-default.json", '{"commands": {"x": {"default": "maybe"}}}');
throws("bad-list.json", '{"commands": {"x": {"ask": ["push"]}}}');

console.log(`${total - failed}/${total} passed`);
process.exit(failed ? 1 : 0);
