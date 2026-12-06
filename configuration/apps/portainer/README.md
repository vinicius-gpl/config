# Portainer BE — painel dos containers e do Swarm

Portainer Business Edition na **Oracle**, em `https://portainer.vinicius-gpl.com`, **só pela VPN**
(`import vpn_only` no `portainer.caddy`). Gerencia o Docker/Swarm da Oracle pelo socket local e a
**Hetzner** por um Edge Agent. A licença é por nó (Swarm de um nó = 1; Oracle e Hetzner somam 2).

```text
Oracle:   Caddy ──443──▶ portainer:9443 (rede proxy, só VPN)      8000/tcp: túnel dos Edge Agents
Hetzner:  portainer_agent (serviço global do Swarm) ──▶ portainer.vinicius-gpl.com (443 e 8000, pela VPN)
```

> O volume `portainer-data` guarda o banco no formato **BE**. A imagem do servidor tem de ser
> `portainer/portainer-ee`: o CE recusa o banco e entra em loop de reinício (502 no Caddy).
> Voltar ao CE exige o procedimento oficial de downgrade, nunca só trocar a imagem.

## Deploy

1. Ansible Deploy: `server` = `oracle`, `step` = `portainer` (sobe o `portainer-ee:lts`, publica o site no Caddy e abre a 8000).
2. Hetzner: cadastre `portainer_edge_id` e `portainer_edge_key` **na mesma linha do host** da secret
   `ANSIBLE_HOSTS_INI` do Environment `hetzner` e rode `server` = `hetzner`, `step` = `portainer-agent`.
   O playbook sobe o agente como serviço global do Swarm (stack `portainer`, serviço `agent`).

## Environment da Hetzner

**Environments** → **Add environment** → **Docker Swarm** → **Edge Agent Standard**, nome `hetzner`.
O painel gera o `EDGE_ID` e a `EDGE_KEY`. Os campos de API e túnel já vêm com
`https://portainer.vinicius-gpl.com` e `portainer.vinicius-gpl.com:8000`.

## Stack com GitOps

**Sources** → **Create source** com a URL do repo (repo público não pede credencial). Em
**Stacks** → **Add stack** → **Repository**: source, `refs/heads/main`, caminho do compose, webhook ligado.
Nome da stack curto, sem repetir o do serviço (o Swarm monta `<stack>_<serviço>`): stack `element` + serviço `web` = `element_web`.

## Diagnóstico

- **502 no Caddy e container em `restarting`:** `docker logs --tail 3 portainer`. "database is set for Portainer Business Edition" = imagem CE com banco BE.
- **Environment `hetzner` Down:** `docker service logs --tail 20 portainer_agent` na Hetzner. A `EDGE_KEY` aponta o endereço do servidor: se decodificar (`base64 -d`) para outro host, é a chave errada.
- **Agente em loop com `lookup tasks.`:** o agente rodando como container comum num nó Swarm; tem de ser serviço (já é, pelo playbook).
