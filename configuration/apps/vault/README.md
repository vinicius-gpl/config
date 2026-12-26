# Vault

Vault da HashiCorp no k3s da Hetzner: onde ficam todos os segredos do cluster. Sobe pelo Argo CD
([`apps/argocd/apps/vault.yaml`](../argocd/apps/vault.yaml)), com o chart `vault` 0.35.0 (Vault 2.2.2) e o que é
deste cluster em [`configuration/clusters/hetzner/vault`](../../clusters/hetzner/vault).

## Como funciona

- **Armazenamento:** um nó, com Raft no PVC (`local-path`, 2 Gi), KV v2 montado em `secret/`. Sem injector,
  porque os apps não falam com o Vault.
- **Entrega:** o External Secrets Operator lê o Vault com o login Kubernetes e cria o Secret de cada app, que o
  Deployment usa como variável de ambiente. As imagens não sabem que o Vault existe.
- **Acesso:** a UI e a API ficam em `https://vault.nostradamus.vinicius-gpl.com`, só pela VPN. Dentro do
  cluster é `http://vault.vault.svc:8200`.
- **Unseal manual:** sem KMS na Hetzner, depois de cada restart do pod ou do servidor o Vault volta selado.
  Os apps que já rodam seguem com o Secret que têm, mas segredo novo só passa depois do unseal.
- **Backup:** o CronJob `vault-snapshot` faz um snapshot do Raft todo dia às 04:00 e manda para o R2. O
  snapshot é cifrado e só abre com as chaves de unseal.

## Onde fica cada credencial

| O quê | Onde |
|---|---|
| Chaves de unseal (5, abre com 3) e root token | **Fora do servidor**, no seu gerenciador de senhas. Nunca no git nem no cluster |
| Segredos dos apps e da plataforma | no Vault, em `secret/<grupo>/<app>/<peça>`: `secret/platform/*` (o cluster) e `secret/acerola/*` (os apps) |
| Cópia que cada app lê | Secret do k3s, cifrado em disco (`secrets-encryption` do k3s) |

## Primeira vez

Pela VPN, com o kubeconfig do k3s (`/etc/rancher/k3s/k3s.yaml` no servidor):

```bash
# 1. Init (uma vez só): guarde as 5 chaves e o root token no gerenciador de senhas
kubectl -n vault exec vault-0 -- vault operator init -key-shares=5 -key-threshold=3

# 2. Unseal (3 das 5 chaves; repetir depois de cada restart)
kubectl -n vault exec -it vault-0 -- vault operator unseal

# 3. Entrar com o root token (só para esta configuração)
kubectl -n vault exec -it vault-0 -- sh
export VAULT_TOKEN=<root token>

# 4. KV v2 em secret/ e login Kubernetes
vault secrets enable -path=secret kv-v2
vault auth enable kubernetes
vault write auth/kubernetes/config kubernetes_host=https://kubernetes.default.svc

# 5. O ESO só lê acerola/* e platform/*
vault policy write external-secrets - <<'EOF'
path "secret/data/acerola/*"  { capabilities = ["read"] }
path "secret/data/platform/*" { capabilities = ["read"] }
EOF
vault write auth/kubernetes/role/external-secrets \
  bound_service_account_names=external-secrets bound_service_account_namespaces=external-secrets \
  policies=external-secrets ttl=1h

# 6. O CronJob do backup só tira snapshot
vault policy write snapshot - <<'EOF'
path "sys/storage/raft/snapshot" { capabilities = ["read"] }
EOF
vault write auth/kubernetes/role/snapshot \
  bound_service_account_names=vault-snapshot bound_service_account_namespaces=vault \
  policies=snapshot ttl=15m
```

Depois disso, o root token não é mais necessário no dia a dia. Revogue com `vault token revoke <root token>`
e gere outro com `vault operator generate-root` quando precisar.

## Segredos

Um caminho por peça, sempre `secret/<grupo>/<app>/<peça>`: o grupo `platform` é a infraestrutura do cluster,
`acerola` são os apps do Acerola (lista no README do `acerola-labs/acerola-gitops`). A política do ESO lê
`secret/data/platform/*` e `secret/data/acerola/*`, com as subpastas.

| Caminho | Chaves | Quem usa |
|---|---|---|
| `secret/platform/zot/htpasswd` | `htpasswd` | zot (login do push e da UI) |
| `secret/platform/image-updater/git` | `username`, `password` (token fine-grained com escrita só no `acerola-gitops`) | Image Updater (commit do `newTag`) |
| `secret/platform/image-updater/webhook` | `GHCR_WEBHOOK_SECRET` (o mesmo do webhook `package` da org `acerola-labs`) | Image Updater (webhook do GHCR) |
| `secret/platform/vault/backup` | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `R2_ENDPOINT`, `BACKUP_BUCKET` | snapshot do Vault |
| `secret/platform/ai-memory/auth` | `AI_MEMORY_AUTH_TOKEN` | ai-memory (token dos agentes e da interface) |
| `secret/acerola/*` | ver o README do `acerola-labs/acerola-gitops` | apps do Acerola |

```bash
vault kv put secret/platform/zot/htpasswd htpasswd="$(htpasswd -nbB <usuario> '<senha>')"
```

O ESO atualiza o Secret em até 1 h. Variável de ambiente não muda num pod que já roda, então depois disso:
`kubectl -n <namespace> rollout restart deployment/<app>`.

## Restaurar um snapshot

```bash
aws s3 cp s3://<bucket>/vault/<data>.snap vault.snap --endpoint-url <R2_ENDPOINT>
kubectl -n vault cp vault.snap vault-0:/tmp/vault.snap
kubectl -n vault exec -it vault-0 -- vault operator raft snapshot restore -force /tmp/vault.snap
```

O Vault restaurado abre com as chaves de unseal da época do snapshot.
