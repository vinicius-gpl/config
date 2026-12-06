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

## Stacks: padrão de nome e criação por código

**Regra de nome.** O Swarm monta o serviço como `<stack>_<serviço>` e esse underscore não se troca.
- **Stack** = o nome do app, curto, em kebab: `element`, `acerola-reader`.
- **Serviço** (chave do compose) = o papel dentro do app, em kebab: `element-web`, `docs`, `relay`.
- Resultado: `element_element-web`, `acerola-reader_docs`. Nunca `element-web_element-web`.

O nome da stack **não existe no compose** (é argumento do `docker stack deploy`, e o `name:` do topo
o Swarm rejeita). Por isso ele mora num registro no Git, `stacks/<stack>.json`, e um script cria a
stack pela API do Portainer, com o repo, a branch, o compose e o webhook, sem digitar nada na tela:

```bash
export PORTAINER_TOKEN=...        # Settings > Users > seu usuário > Access tokens (nunca no repo)
./stack.sh show element           # mostra o registro (sem falar com o Portainer)
./stack.sh up   element           # cria a stack e imprime a URL do webhook
./stack.sh down element --yes     # remove
```

Precisa de `curl` e `jq`, e da VPN ligada (o painel é só VPN). Variáveis que o app precisa
(segredos) vão em `"env": ["NOME"]` no registro e são lidas do shell na hora de criar; os valores
nunca entram no repo. Depois de criada, a stack segue o Git: o webhook (ou o polling da Source) refaz
o deploy quando o compose muda.

Para um app novo: copie `stacks/element.json`, troque `name`, `environment`, `composeFile` e rode `up`.

**Stack Compose com build (repo privado, 100% Git).** Stack de Swarm ignora o `build:` do compose. Para o
Portainer clonar com usuário e token, construir pelo Dockerfile e subir, a stack tem de ser do tipo
**compose**, e a tela de um environment Swarm só cria Swarm, então ela nasce pela API (este script):
- Cadastre a **Source** no Portainer (Sources > Add new) com a URL do repo, **Authentication** ligada,
  usuário e um token fine-grained só de leitura (Contents: Read) naquele repo. O token fica na Source.
- No registro: `"type": "compose"` e `"source": "<nome da Source>"` (ver `stacks/acerola-reader.json`).
- O compose do app usa `build: { context: ..., dockerfile: ... }`, relativo à pasta do compose.
- A cada redeploy (webhook ou polling) o Portainer roda build e depois up.

Ainda não testado neste servidor: a criação de stack compose num nó que é manager de Swarm.

> Mudar o nome de uma stack existente é remover e criar de novo (`down` e `up`): o Swarm não renomeia.

## Diagnóstico

- **502 no Caddy e container em `restarting`:** `docker logs --tail 3 portainer`. "database is set for Portainer Business Edition" = imagem CE com banco BE.
- **Environment `hetzner` Down:** `docker service logs --tail 20 portainer_agent` na Hetzner. A `EDGE_KEY` aponta o endereço do servidor: se decodificar (`base64 -d`) para outro host, é a chave errada.
- **Agente em loop com `lookup tasks.`:** o agente rodando como container comum num nó Swarm; tem de ser serviço (já é, pelo playbook).
