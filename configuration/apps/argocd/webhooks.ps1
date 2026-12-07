# Webhooks do GitHub para o Argo CD e o Image Updater, com um segredo só.
#   pwsh -File configuration/apps/argocd/webhooks.ps1
# Gera um segredo novo, grava na secret ARGOCD_WEBHOOK_SECRET (environment hetzner), cria ou atualiza os
# webhooks e roda o deploy do Argo pela main, que grava o segredo no cluster. Pode rodar de novo: atualiza,
# não duplica. O segredo não aparece na tela.
#   push    → https://<argo>/api/webhook          nos repos config e acerola-gitops (Argo aplica na hora)
#   package → https://<argo>/webhook?type=ghcr.io na org acerola-labs (Image Updater vê a imagem nova na hora)
# Precisa do gh com admin:org_hook: gh auth refresh -h github.com -s admin:org_hook
$ErrorActionPreference = 'Stop'

$Argo = 'https://argo.nostradamus.vinicius-gpl.com'
$Hooks = @(
    @{ Path = 'repos/vinicius-gpl/config/hooks';         Url = "$Argo/api/webhook";          Event = 'push' }
    @{ Path = 'repos/acerola-labs/acerola-gitops/hooks'; Url = "$Argo/api/webhook";          Event = 'push' }
    @{ Path = 'orgs/acerola-labs/hooks';                 Url = "$Argo/webhook?type=ghcr.io"; Event = 'package' }
)

function Invoke-Gh {
    & gh @args
    if ($LASTEXITCODE -ne 0) { throw "gh $($args[0..1] -join ' ') falhou" }
}

# 32 bytes aleatórios em hex
$bytes = [byte[]]::new(32)
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
$S = -join ($bytes | ForEach-Object { $_.ToString('x2') })

try {
    Invoke-Gh secret set ARGOCD_WEBHOOK_SECRET -R vinicius-gpl/config --env hetzner --body $S
    Write-Host 'secret ARGOCD_WEBHOOK_SECRET (hetzner): ok'

    foreach ($h in $Hooks) {
        $id = Invoke-Gh api $h.Path --jq ".[] | select(.config.url == `"$($h.Url)`") | .id"
        $cfg = @('-f', "config[url]=$($h.Url)", '-f', 'config[content_type]=json', '-f', "config[secret]=$S",
                 '-F', 'active=true', '-f', "events[]=$($h.Event)")
        if ($id) {
            Invoke-Gh api -X PATCH "$($h.Path)/$id" @cfg | Out-Null
        } else {
            Invoke-Gh api -X POST $h.Path -f name=web @cfg | Out-Null
        }
        Write-Host "webhook $($h.Path -replace '/hooks$','') ($($h.Event)): ok"
    }
}
finally {
    Remove-Variable S, bytes -ErrorAction SilentlyContinue
}

Invoke-Gh workflow run deploy.yml -R vinicius-gpl/config --ref main -f server=hetzner -f step=argocd
Write-Host 'deploy argocd disparado: https://github.com/vinicius-gpl/config/actions/workflows/deploy.yml'
