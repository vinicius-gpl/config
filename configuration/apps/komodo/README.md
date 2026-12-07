# Komodo (só a remoção)

O Komodo saiu: os apps vão para o k3s pelo Argo CD (`acerola-labs/acerola-gitops`), e o NetBird da Oracle
sobe pelo compose dele (etapa `netbird`). Daqui só ficou o que tira o Komodo dos servidores, pelo workflow
**Ansible Clean**:

| Alvo | O que remove |
|---|---|
| `komodo` | Core e Mongo (`/opt/komodo`) e o `komodo.caddy`. Com *remove_volumes*, o banco e as chaves |
| `komodo-periphery` | o agente (`/opt/komodo-periphery`) |
| `swarm` | sai do Swarm (`docker swarm leave`) e apaga a rede `edge` |

No PLUTO, que não é gerenciado pelo Ansible, o Periphery sai à mão (`docker compose down` na pasta dele).
Depois de tudo, a etapa `leftovers` limpa as pastas, as portas e as redes que sobrarem.
