# Headlamp

Interface web do Kubernetes em `ghcr.io/headlamp-k8s/headlamp:v0.46.0` (o Headlamp não tem LTS: é a release
estável mais nova, no ar desde 15/10). Roda só em cluster (k8s ou k3s), porque é uma tela do próprio cluster.

## Como funciona

- O pod do Headlamp não tem permissão nenhuma no cluster: ele só repassa as chamadas com o token de quem fez login.
- O login é o token da ServiceAccount `headlamp-admin`, com `cluster-admin`. O Kubernetes gera esse token na
  Secret `headlamp-admin-token` (namespace `headlamp`); ele não passa pelo git nem pelo Ansible.
- Acesso só pela VPN: `https://headlamp.nostradamus.vinicius-gpl.com`, com a Policy `vpn-only` do NGINX Ingress
  e o certificado do cert-manager. Em outro cluster, trocar o host e a rede em [`k8s/ingress.yaml`](k8s/ingress.yaml).

## Visual

O plugin [`plugins/acerola-theme`](plugins/acerola-theme/main.js) registra os temas `Acerola escuro` (padrão) e
`Acerola claro`. Quem já escolheu outro tema troca em Settings → General → Theme.

## Rodar

```bash
kubectl apply -k configuration/apps/headlamp
```

Ou uma Application do Argo com `path: configuration/apps/headlamp`.

## Entrar

```bash
kubectl -n headlamp get secret headlamp-admin-token -o jsonpath='{.data.token}' | base64 -d
```

Colar o token na tela de login. Para trocar o token, apagar a Secret `headlamp-admin-token` e aplicar de novo.
