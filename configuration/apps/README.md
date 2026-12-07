# Apps

Cada pasta é um app. O padrão:

- `compose.yml` (ou `compose.<parte>.yml`) e `config/`: o app no Docker, em qualquer servidor.
- `ansible/deploy.yml` e `ansible/clean.yml`: as etapas dos workflows **Ansible Deploy** e **Ansible Clean**
  (cada etapa é uma tag do `configuration/ansible/deploy.yml`).
- `kustomization.yaml` e `k8s/`: o app no cluster, aplicado pelo Argo CD. Uma Application por arquivo em
  [`argocd/apps/`](argocd/apps/), e os valores de cada cluster (host, rede da VPN) em
  [`configuration/clusters/`](../clusters/).
- `README.md`: como funciona, onde ficam os segredos e como rodar.

O guia antigo do Nextcloud com ONLYOFFICE ficou em [`nextcloud-onlyoffice.md`](nextcloud-onlyoffice.md).
