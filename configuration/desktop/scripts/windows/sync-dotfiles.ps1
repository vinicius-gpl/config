<#
.SYNOPSIS
    Sincroniza os dotfiles do Windows para os locais padrões do sistema.
.DESCRIPTION
    Copia ou cria symlinks para:
    - Alacritty (%APPDATA%\alacritty)
    - PowerShell Profile ($PROFILE)
    - WezTerm ($HOME\.wezterm.lua)
    - Zellij (%APPDATA%\zellij\config\config.kdl)
    - Oh My Posh ($HOME\posh.json)
    - Git Hooks (core.hooksPath global; se não houver, $HOME\.config\.git-hooks)
    - Claude Code ($HOME\.claude): CLAUDE.md, keybindings.json e chaves do settings.json
    Arquivos diferentes que já existem no destino ganham uma cópia .bak-<data>.
#>

[CmdletBinding()]
param(
    [switch]$UseSymlinks
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$repoRoot = Resolve-Path "$scriptDir\..\..\..\.."
$dotfilesWin = "$repoRoot\configuration\desktop\dotfiles\windows"

if (-not (Test-Path $dotfilesWin)) {
    Write-Error "Diretório de dotfiles do Windows não encontrado em: $dotfilesWin"
    exit 1
}

Write-Host "🚀 Iniciando sincronização dos dotfiles do Windows..." -ForegroundColor Cyan

function Install-ConfigItem {
    param(
        [string]$Source,
        [string]$DestinationDir,
        [string]$DestinationFileName = $null
    )

    if (-not (Test-Path $DestinationDir)) {
        New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null
    }

    if (-not $DestinationFileName) { $DestinationFileName = Split-Path -Leaf $Source }
    $destPath = Join-Path $DestinationDir $DestinationFileName

    if ($UseSymlinks) {
        if (Test-Path $destPath) { Move-Item -Path $destPath -Destination "$destPath.bak-$stamp" }
        New-Item -ItemType SymbolicLink -Path $destPath -Target $Source | Out-Null
        Write-Host "  [Symlink] $Source -> $destPath" -ForegroundColor Gray
    } else {
        if ((Test-Path $destPath) -and (Get-FileHash $destPath).Hash -ne (Get-FileHash $Source).Hash) {
            Copy-Item -Path $destPath -Destination "$destPath.bak-$stamp"
        }
        Copy-Item -Path $Source -Destination $destPath -Force
        Write-Host "  [Copiado] $Source -> $destPath" -ForegroundColor Gray
    }
}

# Mescla as chaves versionadas no JSON do destino, sem tocar nas demais (hooks e statusLine
# são instalados pelo gstack e pelo Orca em cada máquina).
function Merge-JsonSettings {
    param(
        [string]$Source,
        [string]$Destination
    )

    $wanted = Get-Content $Source -Raw -Encoding UTF8 | ConvertFrom-Json
    $current = [pscustomobject]@{}

    if (Test-Path $Destination) {
        $current = Get-Content $Destination -Raw -Encoding UTF8 | ConvertFrom-Json
        Copy-Item -Path $Destination -Destination "$Destination.bak-$stamp"
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path $Destination) | Out-Null
    }

    foreach ($property in $wanted.PSObject.Properties) {
        $existing = $current.PSObject.Properties[$property.Name]
        if ($existing -and $property.Value -is [pscustomobject] -and $existing.Value -is [pscustomobject]) {
            foreach ($child in $property.Value.PSObject.Properties) {
                $existing.Value | Add-Member -NotePropertyName $child.Name -NotePropertyValue $child.Value -Force
            }
        } else {
            $current | Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value -Force
        }
    }

    [IO.File]::WriteAllText($Destination, ($current | ConvertTo-Json -Depth 32))
    Write-Host "  [Mesclado] $Source -> $Destination" -ForegroundColor Gray
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

# 1. Alacritty
Get-ChildItem "$dotfilesWin\alacritty" -File | ForEach-Object {
    Install-ConfigItem -Source $_.FullName -DestinationDir "$env:APPDATA\alacritty"
}

# 2. PowerShell Profile
$psDir = Split-Path $PROFILE
Install-ConfigItem -Source "$dotfilesWin\powershell\Microsoft.PowerShell_profile.ps1" -DestinationDir $psDir -DestinationFileName (Split-Path -Leaf $PROFILE)

# 3. WezTerm
Install-ConfigItem -Source "$dotfilesWin\wezterm\.wezterm.lua" -DestinationDir "$HOME" -DestinationFileName ".wezterm.lua"

# 4. Zellij
Install-ConfigItem -Source "$dotfilesWin\zellij\config.kdl" -DestinationDir "$env:APPDATA\zellij\config" -DestinationFileName "config.kdl"

# 5. Oh My Posh Theme
Install-ConfigItem -Source "$dotfilesWin\posh\posh.json" -DestinationDir "$HOME" -DestinationFileName "posh.json"

# 6. Git Hooks Globais
# Respeita o core.hooksPath já configurado, para não desligar os hooks que estão lá.
$hooksDir = git config --global --path core.hooksPath
if (-not $hooksDir) {
    $hooksDir = "$HOME\.config\.git-hooks"
    git config --global core.hooksPath $hooksDir
}
Install-ConfigItem -Source "$dotfilesWin\git-hooks\prepare-commit-msg" -DestinationDir $hooksDir

# 7. Claude Code
Install-ConfigItem -Source "$dotfilesWin\claude\CLAUDE.md" -DestinationDir "$HOME\.claude"
Install-ConfigItem -Source "$dotfilesWin\claude\keybindings.json" -DestinationDir "$HOME\.claude"
Merge-JsonSettings -Source "$dotfilesWin\claude\settings.json" -Destination "$HOME\.claude\settings.json"

Write-Host "`n✅ Dotfiles do Windows sincronizados com sucesso!" -ForegroundColor Green
