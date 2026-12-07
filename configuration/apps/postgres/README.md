# Postgres: banco dos apps do hetzner

Um Postgres só (`postgres:19-alpine`, a mesma linha do Neon, que oferece 18 e 19) para os apps do
servidor, cada um com o seu banco e o seu usuário. Substitui o Neon: lá o compute era cobrado por tempo ligado e um app com worker nunca
deixava o banco dormir; aqui ele custa só a memória do container.

> **De saída.** O container `postgres` do hetzner era um Deployment do Komodo, que saiu do repositório. Ele
> segue de pé, sem dono, só até o banco do Acerola Sync (o único app que usa) ir para o cluster: o
> StatefulSet `acerola-sync-postgres` do `acerola-labs/acerola-gitops`, com a migração por `pg_dump`
> descrita no README de lá. Depois, o Ansible Clean `postgres` remove o container e, com `remove_volumes`,
> os dados e os backups.

```text
hetzner
  rede edge (overlay do Swarm)
    ├─ postgres:5432            container `postgres` (era do Komodo), sem porta publicada
    │    volume postgres-data   dados
    │    /opt/postgres/init     10-apps.sh: cria banco e usuário por app (Ansible)
    │    /opt/postgres/backups  pg_dumpall diário, 14 dias (cron do Ansible)
    └─ acerola-sync             → postgres://acerola_sync:…@postgres:5432/acerola_sync
```

## Arquivos

| Arquivo | Vai para | O quê |
|---|---|---|
| `config/init-apps.sh` | `/opt/postgres/init/10-apps.sh` | cria `role` + `database` por variável `PGAPP_<APP>_PASSWORD` |
| `ansible/deploy.yml` | etapa `postgres` | diretórios, script, cron do backup e roda o script no container |
| `ansible/clean.yml` | clean `postgres` | remove o container; com `remove_volumes`, os dados e os backups |

## Backup e restauração

Todo dia às 04:15 UTC o cron grava `/opt/postgres/backups/AAAA-MM-DD.sql.gz` (`pg_dumpall`) e
apaga o que tem mais de 14 dias. Para restaurar um banco:

```bash
zcat /opt/postgres/backups/2026-11-25.sql.gz | docker exec -i postgres psql -U postgres
```

Para trazer dados de outro Postgres (um `pg_dump` do Neon, por exemplo):

```bash
pg_dump "<url de origem>" --no-owner --no-privileges --data-only | docker exec -i postgres psql -U acerola_sync -d acerola_sync
```

## Cuidados

- Sem porta publicada: só quem está na rede `edge` chega nele. Para administrar, `docker exec`.
- `--memory=256m`, `shared_buffers=64MB`, `max_connections=40`: o servidor tem 3,5 GB para tudo.
  Se um app precisar de mais, suba os três juntos.
- Trocar a imagem de versão maior (19 → 20) exige `pg_dumpall` antes, volume novo e restauração
  depois: o volume de dados não é compatível entre versões maiores. Da 18 em diante o volume
  monta `/var/lib/postgresql` (os dados ficam em `<major>/docker` dentro dele).
- Para copiar dados de outro Postgres, a origem precisa ser da mesma versão maior ou mais antiga.
