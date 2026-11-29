#!/usr/bin/env bash
# Tests for nix/render-agents.sh: bash tests/nix/test_render_agents.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
render="$here/../../nix/render-agents.sh"
gw=http://localhost:4000
fails=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

check() { # name, condition...
  local name=$1; shift
  if "$@"; then echo "ok   $name"; else echo "FAIL $name"; fails=$((fails + 1)); fi
}
same() { diff <(jq -S . "$1") <(jq -S . "$2") >/dev/null; }

# 1. A model list gives exactly the expected files.
h=$tmp/one
bash "$render" "$here/fixtures/models.json" "$gw" "$h"
check "pi models.json" same "$h/.pi/agent/models.json" "$here/fixtures/expected/pi-models.json"
check "pi mcp.json" same "$h/.pi/agent/mcp.json" "$here/fixtures/expected/pi-mcp.json"
check "opencode.json" same "$h/.config/opencode/opencode.json" "$here/fixtures/expected/opencode.json"
check "files are 0644" test "$(stat -c %a "$h/.pi/agent/models.json")" = 644

# 2. No models file: the gateway without models, and no default model.
h=$tmp/none
bash "$render" "$tmp/does-not-exist.json" "$gw" "$h"
check "missing file: no pi models" test "$(jq '.providers.agentgateway.models | length' "$h/.pi/agent/models.json")" = 0
check "missing file: no opencode models" test "$(jq '.providers.agentgateway.models | length' "$h/.config/opencode/opencode.json")" = 0
check "missing file: no default model" test "$(jq 'has("model")' "$h/.config/opencode/opencode.json")" = false
check "missing file: mcp still set" same "$h/.pi/agent/mcp.json" "$here/fixtures/expected/pi-mcp.json"

# 3. An id without a "/" is its own opencode key; per-model compat passes through to pi.
h=$tmp/plain
echo '[{"id":"plain","name":"Plain","context":8192,"output":1024,"input":["text"],"reasoning":false,"compat":{"supportsStore":true}}]' > "$tmp/plain.json"
bash "$render" "$tmp/plain.json" "$gw" "$h"
check "plain id: opencode key" test "$(jq -r '.providers.agentgateway.models | keys[0]' "$h/.config/opencode/opencode.json")" = plain
check "plain id: default model" test "$(jq -r .model "$h/.config/opencode/opencode.json")" = agentgateway/plain
check "per-model compat kept" test "$(jq '.providers.agentgateway.models[0].compat.supportsStore' "$h/.pi/agent/models.json")" = true
check "no thinkingLevelMap when not given" test "$(jq '.providers.agentgateway.models[0] | has("thinkingLevelMap")' "$h/.pi/agent/models.json")" = false
check "no samplingParams when not given" test "$(jq '.providers.agentgateway.models[0] | has("samplingParams")' "$h/.pi/agent/models.json")" = false

# 4. pi's sampling settings pass through.
echo '[{"id":"s/m","name":"S","context":8192,"output":1024,"input":["text"],"reasoning":true,"samplingParams":{"temperature":0.7},"samplingParamsByThinkingLevel":{"high":{"top_p":0.95}}}]' > "$tmp/sampling.json"
bash "$render" "$tmp/sampling.json" "$gw" "$h"
check "samplingParams kept" test "$(jq '.providers.agentgateway.models[0].samplingParams.temperature' "$h/.pi/agent/models.json")" = 0.7
check "samplingParamsByThinkingLevel kept" test "$(jq '.providers.agentgateway.models[0].samplingParamsByThinkingLevel.high.top_p' "$h/.pi/agent/models.json")" = 0.95

# 4. A file that isn't valid JSON fails loudly and writes nothing.
h=$tmp/bad
echo 'not json' > "$tmp/bad.json"
check "bad json fails" bash -c '! bash "$0" "$1" "$2" "$3" 2>/dev/null' "$render" "$tmp/bad.json" "$gw" "$h"
check "bad json writes nothing" test ! -e "$h/.pi/agent/models.json"

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
