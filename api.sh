#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

clean() {
  local v="$1"
  v="${v//\[200~/}"
  v="${v//\[201~/}"
  printf '%s' "$v" | tr -d '[:space:][:cntrl:]'
}

main() {
  command -v jq >/dev/null || pkg install -y jq </dev/null

  local url key base code found="" tmp models
  local dir="$HOME/.config/opencode"
  local cfg="$dir/opencode.json"

  read -r -p "Base URL: " url </dev/tty
  read -r -s -p "API-ключ (при вводе не виден): " key </dev/tty
  echo
  url="$(clean "$url")"
  key="$(clean "$key")"
  url="${url%/}"
  url="${url%/chat/completions}"
  url="${url%/models}"

  tmp="$(mktemp)"
  echo "Получаю список моделей..."
  for base in "$url" "$url/v1"; do
    code="$(curl -sSL --max-time 30 -o "$tmp" -w '%{http_code}' \
      -H "Authorization: Bearer $key" "$base/models")" || code="нет связи"
    models="$(jq -c '[(if type=="array" then . else (.data // .models // []) end)[]
      | (.id? // .name?) | strings] | unique' "$tmp" 2>/dev/null)" || models="[]"
    if [ "$code" = "200" ] && [ -n "$models" ] && [ "$models" != "[]" ]; then
      found="$base"
      break
    fi
    echo "$base/models: не подошло ($code)"
  done
  rm -f "$tmp"

  if [ -z "$found" ]; then
    echo "Список моделей не получен. Проверь адрес и ключ."
    exit 1
  fi

  umask 077
  mkdir -p "$dir"
  local old='{}'
  if [ -s "$cfg" ]; then
    cp "$cfg" "$cfg.bak"
    old="$(jq -c . "$cfg" 2>/dev/null)" || old='{}'
  fi

  jq -n --argjson old "$old" --argjson models "$models" \
    --arg url "$found" --arg key "$key" '
    $old
    | if ((.model // "") | startswith("myapi/")) then del(.model) else . end
    | ."$schema" = "https://opencode.ai/config.json"
    | .provider.myapi = {
        npm: "@ai-sdk/openai-compatible",
        name: "Мой API",
        options: {baseURL: $url, apiKey: $key},
        models: ($models | map({(.): {name: .}}) | add)
      }' > "$cfg.new"
  mv -f "$cfg.new" "$cfg"
  chmod 600 "$cfg"

  echo "Найдено моделей: $(jq length <<<"$models")"
  echo "Готово! Запусти mycode и введи /models"
}

main "$@"
