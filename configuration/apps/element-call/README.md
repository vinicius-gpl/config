# 📞 Element Call (só chamadas)

Chamadas de vídeo com criptografia ponta a ponta (MatrixRTC + LiveKit), sem o chat (Element Web), em
**https://elements.oraculo.vinicius-gpl.com** (público). Roda na **Oracle** em Docker Compose, atrás do Caddy, e
quem sobe é o **Ansible** (etapa `element-call`, pelo workflow de deploy).

## Peças (`compose.yml`)

O mínimo para uma chamada: o Element Call não funciona sem um servidor Matrix para o login e a sala.

| Container | Imagem | Papel | Rota no Caddy | Memória |
|---|---|---|---|---|
| `element-call` | `ghcr.io/element-hq/element-call:v0.28.0` | tela da chamada | `/` | 48 MB |
| `element-synapse` | `matrixdotorg/synapse:v1.163.0` | contas e salas (SQLite, sem federação) | `/_matrix`, `/_synapse/client`, `/.well-known/matrix` | 320 MB |
| `element-lk-jwt` | `ghcr.io/element-hq/lk-jwt-service:0.9.0` | confere o login e gera o token da chamada | `/livekit/jwt/` | 48 MB |
| `element-livekit` | `livekit/livekit-server:v1.13.10` | áudio, vídeo e tela, na rede do host | `/livekit/sfu/` (WebSocket) | 192 MB |

As configs ficam em `config/` (templates do Ansible) e o domínio e o IP público em
`configuration/servers/oracle/vars.yml` (`element_call_domain`, `element_call_public_ip`).

## Quem entra

- **Você**: `vinicius`, senha da secret `ELEMENT_CALL_PASSWORD` (environment `oracle`). O deploy cria a conta na
  primeira vez.
- **Convidados**: abrem o link da chamada e criam a conta na própria tela (registro aberto, sem verificação).

## Rede

- **DNS**: `*.oraculo.vinicius-gpl.com` → `168.138.133.78` (Cloudflare, sem proxy). O Caddy tira o certificado.
- **Mídia**: o LiveKit recebe direto no IP público, em `7881/tcp` e `50100-50200/udp`. O deploy abre no
  firewalld; na **Security List da Oracle Cloud** (VCN da instância) essas portas também precisam estar
  liberadas, senão a chamada conecta mas fica sem áudio e vídeo.

## Segredos

Gerados pelo deploy na primeira vez e mantidos em `/opt/element-call` (nada vai para o git): `.env` (chave do
LiveKit) e `synapse-secrets.yaml` (chaves do Synapse), os dois `0600`.

Mais contas, à mão:

```bash
sudo docker exec -it element-synapse register_new_matrix_user -c /config/synapse-secrets.yaml http://localhost:8008
```

## Remover

Workflow **Ansible Clean**, servidor `oracle`, alvo `element-call` (com *remove_volumes*, apaga também as contas, as
salas e os segredos). Depois tire `element_call_enabled` do `vars.yml` da Oracle.
