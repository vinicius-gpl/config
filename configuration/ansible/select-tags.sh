#!/usr/bin/env bash
# Confere a escolha de apps/grupos das Actions contra as tags do playbook e imprime a lista limpa.
# Uso: select-tags.sh <playbook> <lista>   (lista: "all" ou nomes separados por vírgula, ex.: loki,alloy)
# Cada app e cada grupo é uma tag do playbook (grupo = tag que vários apps têm, ex.: monitoring).
set -euo pipefail

playbook="$1"
selected=$(printf '%s' "$2" | tr -d '[:space:]')

if ! printf '%s' "$selected" | grep -Eq '^[a-z0-9_-]+(,[a-z0-9_-]+)*$'; then
  echo "::error::Lista inválida: '$selected'. Use nomes separados por vírgula, ex.: loki,alloy" >&2
  exit 1
fi

if [ "$selected" != "all" ]; then
  known=$(ansible-playbook -i localhost, "$playbook" --list-tags \
    | sed -n 's/.*TASK TAGS: \[\(.*\)\]/\1/p' | tr ',' '\n' | tr -d ' ' | sort -u)
  for name in ${selected//,/ }; do
    if ! printf '%s\n' "$known" | grep -qx -- "$name"; then
      echo "::error::'$name' não é app nem grupo de $(basename "$playbook"). Válidos: $(printf '%s' "$known" | tr '\n' ' ')" >&2
      exit 1
    fi
  done
fi

printf '%s\n' "$selected"
