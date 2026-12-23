#!/usr/bin/env bash
# Escribe los datos de Firebase de esta app para compilarla. No se guardan en el repositorio.
set -euo pipefail
cd "$(dirname "$0")/.."
curl -fsS --retry 3 --retry-all-errors "https://zgpijrznvaskgcmauwxx.supabase.co/functions/v1/merchant-push?client_config=android&app=admin" |
  jq -er '"<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n" +
    ([["google_api_key", .apiKey], ["google_app_id", .appId], ["gcm_defaultSenderId", .messagingSenderId], ["project_id", .projectId]]
      | map("    <string name=\"\(.[0])\" translatable=\"false\">\(.[1])</string>") | join("\n")) + "\n</resources>"' \
  > android/app/src/main/res/values/firebase.xml
