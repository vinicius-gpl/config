# 🚢 Portainer CE — painel dos containers e do Swarm

Portainer Community Edition na **Hetzner**, em `https://portainer.<domain>` (`portainer.acerola.app`).
Gerencia o Docker e o Swarm do próprio servidor pelo socket local e, se precisar, outros servers como
*environments* extras via Edge Agent. Cada stack aponta para o seu repo Git (branch e caminho do compose)
e redeploya por webhook ou polling.

```text
internet ──443──▶ Caddy (Hetzner) ──▶ portainer:9443 (rede proxy)
                                      └── 8000/tcp: túnel dos Edge Agents (outros servers)
```

## Deploy

1. DNS: registro `A` de `portainer.acerola.app` apontando para `178.105.95.169`.
2. GitHub Action **Ansible Deploy**: `server` = `hetzner`, `step` = `portainer` (ou `all`).
   O step sobe o container `portainer/portainer-ce:lts`, publica `config/portainer.caddy` e recarrega o Caddy.
3. Abra `https://portainer.acerola.app` logo após o deploy e crie o admin (o Portainer fecha o
   primeiro acesso depois de alguns minutos sem usuário).
4. O environment **local** (o Docker/Swarm da Hetzner) já aparece sozinho.

## Stack com GitOps

**Stacks** → **Add stack** → **Repository**: URL do repo, branch, caminho do compose.
Ligue **GitOps updates** e escolha **Webhook** (copie a URL para o GitHub) ou **Polling**.
O mesmo nome de stack pode existir em environments diferentes, sem prefixo `prod_`/`homo_`.

## Outro server como environment (opcional)

**Environments** → **Add environment** → **Edge Agent Docker**. Em **Settings** → **Edge Compute**:

- **Portainer API Server URL:** `https://portainer.acerola.app`
- **Portainer tunnel address:** `portainer.acerola.app:8000`

No server remoto, cadastre `portainer_edge_id` e `portainer_edge_key` no inventário e rode o step
`portainer-agent`. A porta `8000/tcp` precisa estar aberta na Hetzner (o step `portainer` já libera no firewalld).

## Acesso

O site é **só VPN**: o `portainer.caddy` importa `vpn_only` e o Caddy derruba qualquer origem fora de
`vpn_cidr`. Quem decide é o IP de origem que o Caddy enxerga, então o DNS de `portainer.<domain>` precisa
levar o cliente pela VPN (rota do IP público no NetBird, como na Oracle, ou IP da VPN no registro). Sem
isso o painel fica inacessível, nunca aberto.

A porta `8000/tcp` (túnel dos Edge Agents) continua publicada: feche-a se não houver Edge Agent.
