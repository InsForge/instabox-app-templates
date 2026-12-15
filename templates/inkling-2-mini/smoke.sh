#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_API_URL:?}
curl -fsS "$base/v1/models" | jq -e 'any(.data[]; .id == "inkling-2-mini")' >/dev/null

chat() {
    curl -fsS --max-time 300 -H 'Content-Type: application/json' --data "$1" "$base/v1/chat/completions"
}
answer=$(chat '{"model":"inkling-2-mini","temperature":0,"max_tokens":2048,
    "messages":[{"role":"user","content":"What is 17 + 25? Reply with only the number."}]}')
jq -e '.choices[0].message.content | test("\\b42\\b")' <<< "$answer" >/dev/null ||
    { echo "Unexpected answer: $answer" >&2; exit 1; }

# A tool call through the inkling tool parser.
call=$(chat '{"model":"inkling-2-mini","temperature":0,"max_tokens":2048,
    "messages":[{"role":"user","content":"What is the weather in Paris? Use the tool."}],
    "tools":[{"type":"function","function":{"name":"get_weather","description":"Current weather for a city",
        "parameters":{"type":"object","properties":{"city":{"type":"string"}},"required":["city"]}}}]}')
jq -e '.choices[0].message.tool_calls[0].function | .name == "get_weather" and (.arguments | fromjson | .city | test("Paris"))' \
    <<< "$call" >/dev/null || { echo "Unexpected tool call: $call" >&2; exit 1; }
echo "Inkling 2 Mini answered on $INSTABOX_GPU_TYPE:$INSTABOX_GPU_COUNT"
