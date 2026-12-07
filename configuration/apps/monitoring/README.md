# Monitoring: Prometheus, Grafana, Loki e Alloy

Um grupo de quatro componentes. **Cada um roda sozinho** ou todos juntos, no Docker (qualquer servidor) ou no cluster
(k8s/k3s).

| Componente | Imagem | O que faz | Docker | Cluster |
|---|---|---|---|---|
| `prometheus` | `prom/prometheus:v2.51.0` + node-exporter + cAdvisor | métricas do host e dos containers | sim | não (por enquanto) |
| `loki` | `grafana/loki:3.6.23` | guarda os logs (30 dias) | sim | sim |
| `alloy` | `grafana/alloy:v1.21.3` | coleta os logs e manda para o Loki | sim (containers do servidor) | sim (pods do nó, DaemonSet) |
| `grafana` | `grafana/grafana:12.4.16` | painéis; datasources Prometheus e Loki já prontos | sim | sim (só Loki) |

Versões: nenhum dos três da Grafana tem LTS. O Grafana 12.4 é a última minor da linha 12, a que recebe correção por
mais tempo; o Loki 3.6 é a linha mais antiga ainda mantida; o Alloy 1.21.3 é o último patch antes da 1.22.

## Como funciona

- Cada componente tem a própria pasta (`compose.yml`, `config/` e, se roda no cluster, `kustomization.yaml` + `k8s/`).
  A config é uma só para Docker e cluster: o Kustomize gera o ConfigMap a partir do mesmo arquivo de `config/`.
- **Docker:** cada componente é um projeto compose próprio (`name:` no compose), em `/opt/monitoring/<componente>`.
  Um não derruba o outro. Todos ficam na rede `proxy` e se acham pelo nome (`loki:3100`, `prometheus:9090`).
- **Cluster:** namespace `monitoring`. O Grafana fica em `https://grafana.nostradamus.vinicius-gpl.com`, só pela VPN
  (Policy `vpn-only`). Loki e Alloy não têm Ingress.
- **Alloy sozinho num servidor sem Loki:** `LOKI_URL` (no `.env` ou no DaemonSet) aponta para o Loki de outro lugar.

## Segredos

- **Senha do admin do Grafana:**
  - **Docker:** vem da secret `GRAFANA_ADMIN_PASSWORD` (GitHub, Environment do servidor). O workflow a passa para o
    Ansible, que escreve `/opt/monitoring/grafana/.env` (modo 0600). Sem a secret, o Ansible gera uma senha
    aleatória só na primeira vez e não mexe mais no `.env`.
  - **Cluster:** fica na Secret `grafana-admin`, criada fora do git com
    `kubectl -n monitoring create secret generic grafana-admin --from-literal=user=admin --from-literal=password='<senha>'`.
  - O Grafana só usa essa senha quando cria o banco. Depois disso, para trocar:
    `docker exec grafana grafana cli admin reset-admin-password '<nova>'`.
- **Loki e Alloy:** não têm segredo. O Loki fica sem login (`auth_enabled: false`), porque só a rede interna chega nele.

## Rodar no Docker (Actions)

**Actions > Ansible Deploy:**

- **Um componente:** escolha `loki`, `alloy`, `grafana` ou `prometheus` em *etapa*.
- **O grupo:** escolha `monitoring`.
- **Vários:** preencha *apps* com `loki,alloy`, por exemplo.

Para que suba também no deploy `all`, defina no `vars.yml` do servidor `monitoring_enabled: true` (o grupo) ou
`<componente>_enabled: true`.

O Grafana é publicado pelo Caddy: adicione `monitoring/grafana/config/grafana.caddy` em `caddy_sites` no `vars.yml`
do servidor. O site fica em `grafana.<domínio>`, só VPN.

Na primeira subida, a stack antiga (um compose só em `/opt/monitoring`) é derrubada. Os volumes `grafana-data` e
`prometheus-data` são reaproveitados.

## Rodar no cluster

```bash
kubectl apply -k configuration/apps/monitoring                  # grupo: namespace + grafana + loki + alloy
kubectl create namespace monitoring                             # componente sozinho: namespace primeiro
kubectl apply -k configuration/apps/monitoring/loki
```

Ou uma Application do Argo com `path` na pasta do grupo ou do componente (com `CreateNamespace=true`).

## Dashboards

**Dashboards > New > Import** no Grafana:

- `1860`: Node Exporter Full (host).
- `14282`: cAdvisor (containers).
- Logs: **Explore > Loki**, por exemplo `{container="caddy"}` no Docker ou `{namespace="argocd"}` no cluster.
