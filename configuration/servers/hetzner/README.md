# Servidor Hetzner (nostradamus)

Servidor dos apps (4 GB). Roda o k3s com a plataforma (Argo CD, Vault, External Secrets, Image Updater, zot,
Headlamp) e os apps do Acerola, que vêm do repositório `acerola-labs/acerola-gitops`.

> Arquitetura completa, fluxos e diagnóstico: [**REDE.md**](../REDE.md) e [`apps/k3s`](../../apps/k3s/README.md).

| Item | Valor |
|---|---|
| IP público | `178.105.95.169` |
| IP na VPN (NetBird, `wt0`) | `100.96.151.221` |
| Domínios | `*.nostradamus.vinicius-gpl.com` (infra) e `*.acerola.app` (apps do Acerola) |
| Variáveis | [`vars.yml`](vars.yml) (não secretas; as secretas ficam no Environment `hetzner` do GitHub) |

## O que o Ansible instala aqui

Só o que precisa existir antes do Argo CD. O resto o Argo aplica a partir do git.

- **base:** Docker, firewalld e a rede `proxy`.
- **netbird-client:** o nó na VPN. O k3s usa o IP do `wt0` como `node-ip`.
- **k3s:** o cluster, com o `registries.yaml` (o pull do `ghcr.io` passa pelo zot), `secrets-encryption` e
  reserva de memória para o sistema.
- **ingress:** NGINX Ingress da F5 e cert-manager.
- **argocd:** o Argo CD e a Application raiz.
- **caddy:** só até o corte. Com `caddy_enabled: false`, a etapa para o Caddy, e o NGINX assume 80/443.

## Inventário

Fica no Environment `hetzner` do GitHub (secret `ANSIBLE_HOSTS_INI`), em YAML. Modelos em
[`HOSTS_FORMATS.md`](../HOSTS_FORMATS.md):

```yaml
all:
  children:
    servers:
      hosts:
        178.105.95.169:
          ansible_user: root
          email: contact@acerola.app          # conta do Let's Encrypt (ClusterIssuer)
          netbird_setup_key: SETUP_KEY_DO_NETBIRD
          netbird_mgmt_url: https://netbird.vinicius-gpl.com
```

## Rodar

Pelo workflow **Ansible Deploy** (servidor `hetzner`), na ordem `k3s`, `ingress` e `argocd`. Pode ser tudo
de uma vez, com *apps* `k3s,ingress,argocd`. Local:

```bash
ansible-playbook -i configuration/servers/hetzner/inventory.yml configuration/ansible/deploy.yml \
  -e @configuration/servers/hetzner/vars.yml --tags k3s,ingress,argocd
```
