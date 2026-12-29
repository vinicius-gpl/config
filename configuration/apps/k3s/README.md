# k3s + NGINX Ingress + Argo CD

Cluster Kubernetes (k3s) na **Hetzner** (codinome `nostradamus`), com um nó só: control plane, apps, Ingress e
Argo CD. A Oracle (`oraculo`) fica só com o NetBird: ela não tem RAM (764 MB) para o servidor k3s, que pede 2 GB.

| Etapa (workflow Ansible Deploy), nesta ordem | Onde | O que faz |
|---|---|---|
| `k3s` | hetzner | servidor k3s (`k3s_version`), preso ao IP do NetBird; sem Traefik, ServiceLB e metrics-server |
| `ingress` | hetzner | NGINX Ingress da F5 nas portas 80/443 do host + cert-manager + ClusterIssuer `letsencrypt` (`apps/ingress`) |
| `argocd` | hetzner | Argo CD completo, com Ingress só VPN (`apps/argocd`) |
| `k3s-agent` | outro servidor | nó extra, entra pelo IP do NetBird da Hetzner (`k3s_server_url`); hoje ninguém usa |

Desinstalar o k3s: workflow **Ansible Clean**, alvo `k3s` (servidor ou agente).

## Domínios

- `*.nostradamus.vinicius-gpl.com` → Hetzner e `*.oraculo.vinicius-gpl.com` → Oracle (Cloudflare). `acerola.app`
  é só para apps do Acerola (Hetzner).
- Cada app declara o próprio domínio num `Ingress` (`ingressClassName: nginx`) com a annotation
  `cert-manager.io/cluster-issuer: letsencrypt`. O certificado sai pelo desafio DNS da Cloudflare, então serve
  também para hosts só VPN.
- Só VPN: a annotation `nginx.org/policies: vpn-only` com uma `Policy` (`k8s.nginx.org/v1`) que libera só
  `vpn_cidr`, e uma zona no DNS do NetBird (**DNS > Zones**) com o host apontando para o IP do NetBird da Hetzner
  (`100.96.151.221`): quem está na VPN chega pelo túnel com a origem `100.96.x`. Fora da VPN, o DNS público leva ao IP
  público e o NGINX recusa. Um cliente NetBird só recebe uma zona nova depois de reconectar (`netbird down && netbird up`).
- Não use rota do NetBird para o IP público da Hetzner: ele é o endpoint do túnel até ela, e a rota derruba o túnel.

## Servidor

- **Pull de imagem:** `/etc/rancher/k3s/registries.yaml` manda o `ghcr.io` para o zot
  (`http://<IP wt0>:30500`, NodePort). Se o zot não responder, o containerd vai direto ao GHCR. O caminho
  não muda: `ghcr.io/acerola-labs/<app>` é `acerola-labs/<app>` no zot.
- **Secrets criptografados:** `secrets-encryption: true` faz o k3s gravar os Secrets cifrados no banco. A
  chave fica em `/var/lib/rancher/k3s/server/cred`. Num cluster que já existia sem isso, depois do
  restart: `k3s secrets-encrypt reencrypt`.
- **Memória:** `system-reserved` e `kube-reserved` (300 MiB cada) ficam fora do alcance dos pods, e o kubelet
  despeja pods quando sobram menos de 200 MiB, antes de o servidor ficar sem memória. Os valores ficam em
  `k3s_system_reserved`, `k3s_kube_reserved` e `k3s_eviction_hard`.

## Argo CD

- `https://argo.nostradamus.vinicius-gpl.com` (só VPN), usuário `vinicius`, senha da secret `ARGOCD_PASSWORD`.
  O `admin` padrão fica desligado.
- Webhook do GitHub: só `/api/webhook` é público (Ingress mergeable: o minion `argocd-ui` leva a Policy `vpn-only`, o
  `argocd-webhook` não). No repo `config`, webhook de `push` para `https://argo.nostradamus.vinicius-gpl.com/api/webhook`
  com o segredo da secret `ARGOCD_WEBHOOK_SECRET`: o Argo atualiza na hora do merge, sem esperar o polling (~3 min).
- Image Updater (app à parte, no namespace `argocd`): host próprio `image-updater.nostradamus.vinicius-gpl.com`, público
  só em `/webhook`. Webhook `package` da org `acerola-labs` para `/webhook?type=ghcr.io`, com o segredo do Vault
  (`platform/image-updater/webhook`): a imagem nova vira commit na hora, e o polling (~2 min) fica de reserva. Para
  criar ou trocar: `configuration/clusters/hetzner/image-updater/webhook.ps1`.
- Apps: cada arquivo em `configuration/apps/argocd/apps/` é uma Application, lida pela Application raiz `apps` na `main`.
- `kubectl` no servidor: `sudo /usr/local/bin/k3s kubectl ...` (o sudo do Rocky não tem `/usr/local/bin` no PATH).

## Segredos (GitHub)

| Secret | Onde | Uso |
|---|---|---|
| `K3S_TOKEN` | environments (valor na `hetzner`) | token do cluster, o mesmo no servidor e nos agentes. Não troque: o k3s não sobe com outro token |
| `ARGOCD_PASSWORD` | environments (valor na `hetzner`) | senha da conta `vinicius` do Argo CD (o Ansible gera o bcrypt) |
| `ARGOCD_WEBHOOK_SECRET` | environments (valor na `hetzner`) | segredo do webhook do GitHub (o mesmo no webhook dos repos `config` e `acerola-gitops`) |
| `CLOUDFLARE_API_TOKEN` | environments (valor na `hetzner`) | DNS Write nas zonas `vinicius-gpl.com` e `acerola.app`, para o cert-manager |

Todo segredo fica no environment do servidor, sem secret de repositório. Os environments `hetzner` e `oracle` têm
os mesmos nomes; onde o servidor não usa a peça, a secret existe vazia.

## NodePorts

Os NodePorts só respondem no IP do NetBird da Hetzner (`nodeport-addresses`). O NetBird descarta o tráfego da VPN que o
host encaminha para um pod, então um NodePort não abre pela VPN: a entrada é sempre o Ingress (rede do host).
