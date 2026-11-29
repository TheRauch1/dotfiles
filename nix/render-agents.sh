#!/usr/bin/env bash
# Write pi's and opencode's configs for an agentgateway:
#
#   render-agents.sh <models.json> <gateway-url> <home>
#
# <models.json> is the machine's own model list (see the README), e.g.
#   [{"id": "local/<model>", "name": "...", "context": 131072, "output": 32768,
#     "input": ["text"], "reasoning": true}]
# with optional per-model "compat", "thinkingLevelMap", "samplingParams" and
# "samplingParamsByThinkingLevel" (all pi). A
# missing file means no models. Writes <home>/.pi/agent/{models,mcp}.json and
# <home>/.config/opencode/opencode.json; nothing if the list doesn't parse.
set -euo pipefail
models_file=$1 gw=${2%/} home=$3

models='[]'
if [[ -e $models_file ]]; then
  models=$(jq -ce 'if type == "array" then . else error("not a list of models") end' "$models_file") || {
    echo "render-agents: $models_file is not a JSON list of models; agent configs left as they were" >&2
    exit 1
  }
fi

pi_models=$(jq -n --argjson m "$models" --arg gw "$gw" '{
  providers: {
    agentgateway: {
      name: "agentgateway",
      api: "openai-completions",
      baseUrl: "\($gw)/v1",
      apiKey: "unused",
      # llama.cpp-friendly defaults; a model can override them with "compat".
      compat: {
        supportsDeveloperRole: false,
        supportsStore: false,
        maxTokensField: "max_tokens",
        supportsReasoningEffort: true
      },
      models: [$m[] | {
        id, name, input, reasoning,
        contextWindow: .context,
        maxTokens: .output,
        cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 }
      } + (if .compat then { compat } else {} end)
        + (if .thinkingLevelMap then { thinkingLevelMap } else {} end)
        + (if .samplingParams then { samplingParams } else {} end)
        + (if .samplingParamsByThinkingLevel then { samplingParamsByThinkingLevel } else {} end)]
    }
  }
}')

pi_mcp=$(jq -n --arg gw "$gw" '{
  mcpServers: {
    gateway: {
      url: "\($gw)/mcp",
      description: "Library docs (Context7) and other tools, through agentgateway.",
      exposure: "direct"
    }
  }
}')

opencode=$(jq -n --argjson m "$models" --arg gw "$gw" '
  # opencode names a model by its id without the gateway prefix.
  def key: (.id | if contains("/") then sub("^[^/]*/"; "") else . end);
  {
    "$schema": "https://opencode.ai/config.json",
    providers: {
      agentgateway: {
        name: "agentgateway",
        package: "@opencode/ai/providers/openai-compatible",
        # Required by the package; the gateway ignores it.
        settings: { baseURL: "\($gw)/v1", apiKey: "unused" },
        models: ($m | map({ key: key, value: {
          name,
          modelID: .id,
          capabilities: { tools: true, input, output: ["text"] },
          limit: { context, output }
        }}) | from_entries)
      }
    },
    mcp: { servers: { gateway: { type: "remote", url: "\($gw)/mcp", oauth: false } } }
  } + (if ($m | length) > 0 then { model: "agentgateway/\($m[0] | key)" } else {} end)')

write() { # path, content: a real file (the agents write back to these), 0644
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1.tmp"
  chmod 644 "$1.tmp"
  mv "$1.tmp" "$1"
}
write "$home/.pi/agent/models.json" "$pi_models"
write "$home/.pi/agent/mcp.json" "$pi_mcp"
write "$home/.config/opencode/opencode.json" "$opencode"
