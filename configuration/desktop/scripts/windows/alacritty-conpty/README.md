# ConPTY atualizado para o Alacritty (Windows 10)

## Problema

No Windows 10 o **zellij não funciona no Alacritty**, só no Windows Terminal.

## Causa

No Windows os programas de linha de comando não falam direto com o terminal. No meio
existe o **ConPTY** (Pseudo Console), que traduz a saída do programa em sequências de
escape (cores, cursor, mouse) e o teclado/mouse do terminal em entrada para o programa:

```
Alacritty  ⇄  ConPTY (host do console)  ⇄  pwsh / zellij
 (desenha)     (traduz sequências de terminal)   (o programa)
```

Existem duas versões do ConPTY:

| Versão | Onde fica | Processo host |
| --- | --- | --- |
| Do Windows | `kernel32.dll` (função `CreatePseudoConsole`) | `C:\Windows\system32\conhost.exe` |
| Separada | `conpty.dll` | `OpenConsole.exe` |

A do **Windows 10** (build 19045) é antiga e não recebe mais as correções que o zellij
precisa. O **Windows Terminal** (e o VS Code) trazem a versão separada junto, por isso o
zellij funciona neles.

## Solução

O Alacritty procura um `conpty.dll` **na mesma pasta do `alacritty.exe`**. Se encontrar,
usa essa versão; senão, volta para a do Windows. Basta colocar `conpty.dll` e
`OpenConsole.exe` ao lado do executável — nada é instalado no sistema.

## Origem dos arquivos

- Pacote NuGet oficial: [`Microsoft.Windows.Console.ConPTY`](https://www.nuget.org/packages/Microsoft.Windows.Console.ConPTY)
- Código-fonte (MIT): [github.com/microsoft/terminal](https://github.com/microsoft/terminal) — o mesmo do Windows Terminal
- Ambos os arquivos são assinados digitalmente por **Microsoft Corporation**; o script
  aborta se a assinatura não for válida.

Os binários **não são versionados** neste repositório: o script baixa sempre do NuGet.

## Uso

Feche todas as janelas do Alacritty e rode em **outro terminal** (ex.: Windows Terminal),
pois com o Alacritty aberto o `conpty.dll` fica travado:

```powershell
# Instalar a versão fixada (1.24.260710001)
.\install-conpty.ps1

# Última versão estável / versão específica
.\install-conpty.ps1 -Version latest
.\install-conpty.ps1 -Version 1.24.260710001

# Pasta do Alacritty manual (se não estiver no PATH)
.\install-conpty.ps1 -AlacrittyDir "C:\caminho\alacritty"

# Desfazer (volta ao ConPTY do Windows)
.\install-conpty.ps1 -Uninstall
```

Se a política de execução bloquear o script:

```powershell
powershell -ExecutionPolicy Bypass -File .\install-conpty.ps1
```

O script detecta a pasta pelo comando `alacritty` e resolve o shim do scoop
(`scoop\shims\alacritty.shim` → `scoop\apps\alacritty\current`).

> **Atenção (scoop):** `scoop update alacritty` cria uma pasta nova para a versão e os
> arquivos somem. **Rode o script novamente após cada atualização.**

> **Versão fixada:** a `1.25.260930003` quebra o pwsh dentro do zellij (prompt do
> oh-my-posh sem cor, sugestões do PSReadLine desenhadas longe do cursor). Por isso o
> script instala a `1.24.260710001` por padrão. Teste novas versões com `-Version`.

## Verificar se está funcionando

Com o Alacritty aberto, o `conpty.dll` carregado deve ser o da pasta do Alacritty e o
`OpenConsole.exe` deve aparecer como processo filho:

```powershell
(Get-Process alacritty).Modules | Where-Object ModuleName -eq 'conpty.dll' | Select-Object FileName

Get-CimInstance Win32_Process -Filter "Name = 'OpenConsole.exe'" | Select-Object ProcessId, ParentProcessId, ExecutablePath
```

Se só aparecer `conhost.exe`, o Alacritty ainda está usando o ConPTY do Windows.

## O zellij também precisa dele (0.46+)

O zellij 0.46 tem o ConPTY próprio dele: se não achar um `conpty.dll`, usa o do Windows e
registra no log `Windows pseudoconsole: using the system default from kernel32.dll`. Esse
descarta sequências de escape (respostas de cor OSC 10/11, sixel, kitty) e os programas
dentro do pane passam a detectar o tema errado (tudo branco). O `alacritty.toml` aponta
`ZELLIJ_CONPTY_DLL` para o mesmo `conpty.dll` da pasta do Alacritty, então basta rodar o
`install-conpty.ps1` depois de cada `scoop update alacritty`. Para conferir:

```powershell
Select-String "$env:TEMP\zellij\zellij-log\zellij.log" -Pattern 'pseudoconsole' | Select-Object -Last 1
```

Deve aparecer `loaded conpty.dll from ...alacritty\current\conpty.dll`. A variável só vale
para servidores iniciados depois dela: uma sessão que já estava rodando precisa ser reiniciada.

## Pane em branco, sem prompt (sessão ressuscitada)

Sintoma: o zellij abre, mostra as abas e o pane fica vazio; nenhum `pwsh` aparece como filho do
`zellij.exe`. No log (`%TEMP%\zellij\zellij-log\zellij.log`) vem `no ConPTY terminal found for id 0`
e **não** aparece a linha `Windows pseudoconsole: ...`.

Causa: `session_serialization true`. O zellij grava a sessão em cache e, ao reabrir a `main`
depois de o servidor cair, a ressuscita; no Windows (0.45 e 0.46.1) o pane ressuscitado nasce
sem ConPTY. Reproduzido com `zellij list-sessions` mostrando `(EXITED - attach to resurrect)`.

Correção: `session_serialization false` no `config.kdl` (já está no dotfile). Se uma sessão
ressuscitada já existir, apague-a: `zellij kill-session main; zellij delete-session --force main`.

## Pane em branco só quando o Alacritty abre pelo Explorer

Sintoma: igual ao da seção anterior (pane vazio, sem `pwsh` filho do servidor, `no ConPTY terminal
found for id 0`, sem a linha `Windows pseudoconsole`), mas **a sessão é nova**, sem cache. Abre
normal se o Alacritty for aberto por um terminal; quebra quando vem do Explorer (atalho, menu
Iniciar). Reproduzido com um `.lnk` aberto via `explorer.exe`.

Causa: com `default_shell "pwsh.exe"` o servidor do zellij não resolvia o shell no ambiente herdado
do Explorer. Correção: caminho absoluto no `config.kdl`
(`C:\Users\vinicius\scoop\apps\pwsh\current\pwsh.exe`; `current` é junção do scoop e sobrevive a updates).
