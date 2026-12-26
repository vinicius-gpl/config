# ai-memory

[ai-memory](https://github.com/akitaonrails/ai-memory) 3.8.2 no k3s da Hetzner: uma memória só para os agentes
de código (Claude Code, Codex, Cursor) de todos os PCs.

## Como funciona

- **Deploy:** o Argo CD aplica [`apps/argocd/apps/ai-memory.yaml`](../argocd/apps/ai-memory.yaml), que aponta para
  [`configuration/clusters/hetzner/ai-memory`](../../clusters/hetzner/ai-memory). O Ansible não participa.
- **Endereço:** `https://ai-memory.nostradamus.vinicius-gpl.com`, **público**, sem VPN. A interface fica em `/web`
  e o MCP em `/mcp`.
- **Acesso:** toda rota com dados exige o token. O projeto não recomenda expor à internet; aqui a proteção é o
  HTTPS e o token, então ele precisa ser longo e aleatório.
- **Token:** fica no Vault, em `secret/platform/ai-memory/auth`. O External Secrets cria a Secret `ai-memory-auth`,
  que o pod lê como variável de ambiente. Sem ela, o pod não sobe.
- **Dados:** wiki em Markdown (git) e SQLite no PVC `data-ai-memory-0` (`local-path`, no disco do servidor).
  Ainda **sem backup** para fora do nó.
- **Busca:** por texto. Embeddings e LLM ficam desligados: poupa RAM e nada é enviado a provedor.

## Token

Gerar 32 bytes aleatórios e gravar no Vault:

```bash
vault kv put secret/platform/ai-memory/auth AI_MEMORY_AUTH_TOKEN="$(openssl rand -hex 32)"
```

Para trocar: gravar o novo no Vault, esperar o External Secrets (até 1 h), rodar
`kubectl -n ai-memory rollout restart statefulset/ai-memory` e refazer a instalação em cada PC.

## Em cada PC

Com o binário `ai-memory` instalado:

```bash
ai-memory install-mcp --client claude-code --apply \
  --server-url https://ai-memory.nostradamus.vinicius-gpl.com/mcp --auth-token <token>
ai-memory install-hooks --agent claude-code --apply \
  --server-url https://ai-memory.nostradamus.vinicius-gpl.com --auth-token <token>
```

Não rodar `ai-memory setup`: ele instala um servidor local. O projeto é reconhecido pelo remote do git, então o
caminho da pasta pode ser diferente em cada PC.

Na interface web, entrar com qualquer usuário e o token como senha.
