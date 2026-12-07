# Webhook do GHCR para o Image Updater (evento package da org acerola-labs).
#   gh auth refresh -h github.com -s admin:org_hook   (uma vez: o gh precisa poder criar webhook na org)
#   pwsh -File configuration/clusters/hetzner/image-updater/webhook.ps1
# Gera um segredo novo e copia para a área de transferência, espera você gravar no Vault e cria (ou atualiza)
# o webhook da org com o mesmo valor. O segredo não aparece na tela. Pode rodar de novo para trocar o segredo:
# depois, reinicie o argocd-image-updater-controller (Headlamp ou Argo), porque o pod só lê o valor na subida.
$ErrorActionPreference = 'Stop'

$Url = 'https://image-updater.nostradamus.vinicius-gpl.com/webhook?type=ghcr.io'
$Hooks = 'orgs/acerola-labs/hooks'

$bytes = [byte[]]::new(32)
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
$S = -join ($bytes | ForEach-Object { $_.ToString('x2') })

try {
    Set-Clipboard -Value $S
    Write-Host 'Segredo novo copiado. No Vault (pela VPN), grave e depois volte aqui:'
    Write-Host '  caminho: secret/platform/image-updater/webhook'
    Write-Host '  chave:   GHCR_WEBHOOK_SECRET  (valor: Ctrl+V)'
    Read-Host 'Enter quando tiver gravado' | Out-Null

    $id = gh api $Hooks --jq ".[] | select(.config.url == `"$Url`") | .id"
    if ($LASTEXITCODE -ne 0) { throw 'Sem acesso aos webhooks da org: rode gh auth refresh -h github.com -s admin:org_hook' }
    $cfg = @('-f', "config[url]=$Url", '-f', 'config[content_type]=json', '-f', "config[secret]=$S",
             '-F', 'active=true', '-f', 'events[]=package')
    if ($id) {
        gh api -X PATCH "$Hooks/$id" @cfg | Out-Null
    } else {
        gh api -X POST $Hooks -f name=web @cfg | Out-Null
    }
    if ($LASTEXITCODE -ne 0) { throw 'Falhou ao gravar o webhook da org acerola-labs' }
    Write-Host 'webhook acerola-labs (package): ok'
}
finally {
    Set-Clipboard -Value ' '
    Remove-Variable S, bytes -ErrorAction SilentlyContinue
}
