# 📞 Element Call (só chamadas) no k3s

Chamadas de vídeo com criptografia ponta a ponta (MatrixRTC + LiveKit), sem o chat (Element Web), em
**https://elements.nostradamus.vinicius-gpl.com** (público). Roda no k3s da Hetzner e quem sobe é o **Argo CD**.

## Peças (`k8s/`)

| Recurso | Imagem | Papel | Rota no Ingress |
|---|---|---|---|
| `element-call` | `ghcr.io/element-hq/element-call:v0.28.0` | tela da chamada | `/` |
| `synapse` | `matrixdotorg/synapse:v1.163.0` | contas e salas (sem federação) | `/_matrix`, `/_synapse/client`, `/.well-known/matrix` |
| `lk-jwt` | `ghcr.io/element-hq/lk-jwt-service:0.9.0` | confere o login e gera o token da chamada | `/livekit/jwt/` |
| `livekit` | `livekit/livekit-server:v1.13.10` | áudio, vídeo e tela; rede do host, `7881/tcp` e `50100-50200/udp` | `/livekit/sfu/` (WebSocket) |

O `register-user` (Job `PostSync` do Argo CD) cria a conta `vinicius` depois de cada sync, se ela ainda não existir.

## Quem entra

- **Você**: `vinicius`, senha da secret `ELEMENT_CALL_PASSWORD` (environments `hetzner` e `oracle`).
- **Convidados**: abrem o link da chamada e criam a conta na própria tela (registro aberto, sem verificação).

## Deploy

> **Fora da fase 1.** A Application está guardada em [`argocd-application.yaml`](argocd-application.yaml), fora
> de `configuration/apps/argocd/apps/`, então o Argo não sobe o Element Call. Para voltar, mova o arquivo
> de volta para lá (e rode a etapa `element-call` do Ansible).

1. **Argo CD**: a Application `element-call` (`configuration/apps/argocd/apps/element-call.yaml`) acompanha a
   `main`, com sync automático. Mudou `k8s/` e chegou na `main`, o Argo aplica.
2. **Ansible**, etapa `element-call` (workflow Ansible Deploy, servidor `hetzner`): cria a Secret
   `element-call-secrets` (chaves do Synapse e do LiveKit, geradas uma vez e reaproveitadas, e a senha do
   `vinicius`) e abre as portas do LiveKit no firewalld. Nada disso vai para o git (o repositório é público).

Mais contas, à mão:

```bash
sudo /usr/local/bin/k3s kubectl -n element-call exec deploy/synapse -- \
  register_new_matrix_user -c /config/homeserver.yaml -c /secrets/synapse-secrets.yaml http://localhost:8008
```

## Remover

Tire `configuration/apps/argocd/apps/element-call.yaml` da `main` (o Argo apaga os recursos) e rode o workflow
**Ansible Clean**, alvo `element-call` (com *remove_volumes*, apaga também o namespace e os dados do Synapse).
