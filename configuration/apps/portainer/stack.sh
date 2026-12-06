#!/usr/bin/env bash
# Cria, mostra ou remove uma stack do Portainer a partir do registro stacks/<stack>.json.
# O nome da stack mora no Git (o Swarm monta <stack>_<serviço>), nada é digitado na tela.
#
# Registro (stacks/<stack>.json): name, environment, reference, composeFile, webhook, env, e:
#   "type": "swarm" (padrão) ou "compose". Stack de Swarm ignora o build: do compose; a stack
#            "compose" constrói a partir do Dockerfile a cada deploy (o Portainer faz build e up).
#   "source": nome da Source do Portainer (guarda a URL, o usuário e o token do Git). Sem ela,
#            usa "repository" (URL pública).
#
#   PORTAINER_TOKEN=<token> ./stack.sh up   element       cria a stack (não faz nada se já existe)
#   PORTAINER_TOKEN=<token> ./stack.sh down element --yes remove a stack
#   ./stack.sh show element                               mostra o registro, sem falar com o Portainer
#
# STACK_REFERENCE troca a branch do registro na hora (ex.: refs/heads/feature/x), sem editar o arquivo.
# Token: Portainer > Settings > Users > seu usuário > Access tokens. Nunca vai para o repositório.
# O painel é só VPN: rode com a VPN ligada. PORTAINER_URL troca o endereço do painel.
# Variáveis do registro ("env") são lidas do ambiente do shell na hora de criar a stack.
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
url="${PORTAINER_URL:-https://portainer.vinicius-gpl.com}"
cmd="${1:-}"
stack="${2:-}"

usage() {
  sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 1
}

[ -n "$cmd" ] && [ -n "$stack" ] || usage
file="$dir/stacks/$stack.json"
[ -f "$file" ] || { echo "Registro não encontrado: $file" >&2; exit 1; }

if [ "$cmd" = "show" ]; then
  cat "$file"
  echo "Stack swarm: nome no Swarm <name>_<serviço>. Stack compose: containers <name>-<serviço>-1."
  exit 0
fi

command -v jq >/dev/null || { echo "Precisa do jq." >&2; exit 1; }

field() { jq -r --arg k "$1" '.[$k] // empty' "$file"; }
name="$(field name)"
environment="$(field environment)"

: "${PORTAINER_TOKEN:?Defina PORTAINER_TOKEN (Settings > Users > Access tokens)}"
api() { curl --fail --silent --show-error --header "X-API-Key: $PORTAINER_TOKEN" "$@"; }

endpoint_id="$(api "$url/api/endpoints" | jq -r --arg n "$environment" '.[] | select(.Name == $n) | .Id')"
[ -n "$endpoint_id" ] || { echo "Environment não encontrado no Portainer: $environment" >&2; exit 1; }

stack_id="$(api "$url/api/stacks" | jq -r --arg n "$name" --argjson e "$endpoint_id" '.[] | select(.Name == $n and .EndpointId == $e) | .Id')"

case "$cmd" in
  up)
    if [ -n "$stack_id" ]; then
      echo "A stack $name já existe em $environment (id $stack_id): nada a fazer."
      exit 0
    fi

    type="$(field type)"; type="${type:-swarm}"
    source_name="$(field source)"
    source_id=""
    if [ -n "$source_name" ]; then
      source_id="$(api "$url/api/gitops/sources" | jq -r --arg n "$source_name" '(if type == "array" then . else (.items // .sources // []) end)[] | select(.name == $n) | .id' | head -1)"
      [ -n "$source_id" ] || { echo "Source não encontrada no Portainer: $source_name" >&2; exit 1; }
    fi
    swarm_id=""
    [ "$type" = "swarm" ] && swarm_id="$(api "$url/api/endpoints/$endpoint_id/docker/swarm" | jq -r '.ID')"

    env_pairs='[]'
    for variable in $(jq -r '.env[]?' "$file"); do
      value="${!variable:?Defina $variable no ambiente (a stack $name precisa dela)}"
      env_pairs="$(jq -c --arg n "$variable" --arg v "$value" '. + [{name: $n, value: $v}]' <<<"$env_pairs")"
    done

    webhook=""
    if [ "$(field webhook)" = "true" ]; then
      webhook="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen 2>/dev/null || python -c 'import uuid; print(uuid.uuid4())')"
      webhook="$(tr 'A-Z' 'a-z' <<<"$webhook")"
    fi

    body="$(jq -n \
      --arg name "$name" --arg swarm "$swarm_id" --arg sid "$source_id" \
      --arg repo "$(field repository)" --arg ref "${STACK_REFERENCE:-$(field reference)}" \
      --arg compose "$(field composeFile)" --arg webhook "$webhook" \
      --argjson env "$env_pairs" \
      '{Name: $name, RepositoryReferenceName: $ref, ComposeFile: $compose, Env: $env}
       + (if $swarm != "" then {SwarmID: $swarm} else {} end)
       + (if $sid != "" then {SourceID: ($sid | tonumber)} else {RepositoryURL: $repo} end)
       + (if $webhook != "" then {AutoUpdate: {Webhook: $webhook}} else {} end)')"

    route="swarm"; [ "$type" = "compose" ] && route="standalone"
    api --request POST --header "Content-Type: application/json" --data "$body" \
      "$url/api/stacks/create/$route/repository?endpointId=$endpoint_id" >/dev/null
    echo "Stack $name ($type) criada em $environment."
    [ -z "$webhook" ] || echo "Webhook: $url/api/stacks/webhooks/$webhook"
    ;;

  down)
    [ -n "$stack_id" ] || { echo "A stack $name não existe em $environment."; exit 0; }
    [ "${3:-}" = "--yes" ] || { echo "Remove a stack $name de $environment. Rode de novo com --yes." >&2; exit 1; }
    api --request DELETE "$url/api/stacks/$stack_id?endpointId=$endpoint_id&external=false" >/dev/null
    echo "Stack $name removida de $environment."
    ;;

  *) usage ;;
esac
