#!/usr/bin/env bash
# Cria, mostra ou remove uma stack do Portainer a partir do registro stacks/<stack>.json.
# O nome da stack mora no Git (o Swarm monta <stack>_<serviço>), nada é digitado na tela.
#
#   PORTAINER_TOKEN=<token> ./stack.sh up   element       cria a stack (não faz nada se já existe)
#   PORTAINER_TOKEN=<token> ./stack.sh down element --yes remove a stack
#   ./stack.sh show element                               mostra o registro, sem falar com o Portainer
#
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
  echo "Nome no Swarm: <name>_<serviço do compose>"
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

    swarm_id="$(api "$url/api/endpoints/$endpoint_id/docker/swarm" | jq -r '.ID')"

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
      --arg name "$name" --arg swarm "$swarm_id" \
      --arg repo "$(field repository)" --arg ref "$(field reference)" \
      --arg compose "$(field composeFile)" --arg webhook "$webhook" \
      --argjson env "$env_pairs" \
      '{Name: $name, SwarmID: $swarm, RepositoryURL: $repo, RepositoryReferenceName: $ref,
        ComposeFile: $compose, Env: $env}
       + (if $webhook != "" then {AutoUpdate: {Webhook: $webhook}} else {} end)')"

    api --request POST --header "Content-Type: application/json" --data "$body" \
      "$url/api/stacks/create/swarm/repository?endpointId=$endpoint_id" >/dev/null
    echo "Stack $name criada em $environment."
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
