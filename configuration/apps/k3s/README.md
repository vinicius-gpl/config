# k3s + Argo CD

Cluster Kubernetes (k3s) na **Hetzner**, com um nó só: control plane, apps e Argo CD (`apps/argocd`).
A Oracle fica só com o NetBird: ela não tem RAM (764 MB) para o servidor k3s, que pede 2 GB.

| Etapa (workflow Ansible Deploy) | Onde | O que faz |
|---|---|---|
| `k3s` | hetzner | instala o servidor k3s (`k3s_version`), preso ao IP do NetBird |
| `argocd` | hetzner | instala o Argo CD pelo helm-controller do k3s (`argocd_chart_version`) |
| `k3s-agent` | outro servidor | nó extra, entra pelo IP do NetBird da Hetzner (`k3s_server_url`); hoje ninguém usa |

Desinstalar: workflow **Ansible Clean**, alvo `k3s` (servidor ou agente).

## Acesso (só VPN)

- Os NodePorts só respondem no IP do NetBird da Hetzner (`nodeport-addresses`), nunca no IP público. Mas o NetBird
  descarta o tráfego da VPN que o host encaminha para um pod (NodePort), então o que precisa ser aberto pela VPN usa
  a rede do host, como o Argo CD.
- Argo CD: `http://100.96.151.221:8080` (rede do host; o firewalld não abre a 8080 no IP público), usuário `admin`.
  Senha inicial:
  `sudo /usr/local/bin/k3s kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d`
- `kubectl` no servidor: `sudo /usr/local/bin/k3s kubectl ...` (o sudo do Rocky não tem `/usr/local/bin` no PATH).

## Segredos

- `K3S_TOKEN` (secret do repositório): token do cluster, o mesmo no servidor e nos agentes.

## Sem Traefik, ServiceLB e metrics-server

O Caddy do host já usa 80/443 e o metrics-server só gastaria RAM. Entram quando os apps precisarem.
