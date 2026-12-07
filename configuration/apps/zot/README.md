# zot

Registry OCI (imagens de container) em `ghcr.io/project-zot/zot:v2.1.23`. O zot não tem LTS: a versão
fixada é a estável anterior à mais nova, já com um mês no ar.

## Como funciona

- Um binário só, sem banco. Toda a config está em [`config/config.json`](config/config.json), a mesma para
  Docker e para o cluster.
- Dados em `/var/lib/zot` (volume `zot-data` no Docker, PVC `data-zot-0` no cluster).
- Escuta HTTP na porta 5000. O TLS fica com quem está na frente: Caddy no servidor, Ingress no cluster.
- Push e pull só com login (htpasswd). UI web e busca ligadas, scrub diário e métricas em `/metrics`.

## Espelho do GHCR

Além de registry com login, o zot é o espelho das imagens do Acerola (extensão `sync` no `config.json`):

- **Sob demanda:** quando alguém pede `acerola-labs/<app>` e a tag ainda não está aqui, o zot busca no
  `ghcr.io` na hora (`onDemand`) e guarda. A cada 6 h ele também busca as tags novas (`pollInterval`), então a
  maioria dos pulls já encontra a imagem pronta.
- **Leitura sem login, só do espelho:** `acerola-labs/**` aceita pull anônimo, porque as imagens são públicas
  no GHCR. Todo o resto continua com login.
- **No k3s:** o containerd puxa `ghcr.io/…` pelo zot (`registries.yaml` do `apps/k3s`, NodePort 30500 no IP
  da VPN, em `configuration/clusters/hetzner/zot`). Se o zot cair, ele vai direto ao GHCR.
- **No cluster, o htpasswd vem do Vault** (`secret/platform/zot/htpasswd`), pelo External Secrets.

## Senha (htpasswd, fora do git)

Gerar o arquivo (bcrypt):

```bash
docker run --rm httpd:2.4-alpine htpasswd -nbB <usuario> '<senha>' > htpasswd
```

- **Docker:** copiar para `configuration/apps/zot/config/htpasswd` no servidor (está no `.gitignore`).
- **Cluster:** `kubectl create namespace zot && kubectl -n zot create secret generic zot-htpasswd --from-file=htpasswd`.

Fica em texto no disco do servidor ou na Secret do cluster (base64, sem criptografia), só com o hash bcrypt.

## Rodar

**Qualquer servidor com Docker** (rede `proxy` e Caddy já no ar):

```bash
cd configuration/apps/zot
docker compose up -d
```

E incluir [`config/zot.caddy`](config/zot.caddy) nos sites do Caddy (`registry.<domínio>`).

**Cluster k8s/k3s** (ingress NGINX e cert-manager com o ClusterIssuer `letsencrypt`):

```bash
kubectl apply -k configuration/apps/zot
```

Ou uma Application do Argo com `path: configuration/apps/zot`. Em outro cluster, trocar o host em
[`k8s/ingress.yaml`](k8s/ingress.yaml).

## Usar

```bash
docker login registry.nostradamus.vinicius-gpl.com
docker tag minha-imagem registry.nostradamus.vinicius-gpl.com/minha-imagem:1.0
docker push registry.nostradamus.vinicius-gpl.com/minha-imagem:1.0
```

No cluster, o pull usa uma Secret `kubernetes.io/dockerconfigjson` em `imagePullSecrets`.
