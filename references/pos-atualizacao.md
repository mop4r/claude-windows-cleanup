# Depois de uma atualização de versão do Windows (ex.: 24H2 → 25H2)

Rodar depois do primeiro reinício, já na versão nova (conferir com `(Get-CimInstance Win32_OperatingSystem).BuildNumber`).

**Primeiro passo:** `scripts/desfazer.ps1 -Verificar`. Ele lista cada ajuste registrado como `aplicado`, `revertido`
(a atualização voltou o valor de antes) ou `mudou`. Para os revertidos, rodar de novo o script do lote
(`telemetria.ps1` com os mesmos extras, `ajustes.ps1`, `inicializacao.ps1 -Desligar`), que é idempotente.

## 1. Restos da atualização
| Item | Tamanho típico | Ação |
|---|---|---|
| `C:\Windows.old` | 15 a 30 GB | **Perguntar.** Apagar acaba com o "Voltar para a versão anterior" (10 dias). se o usuário autorizar: `cleanmgr` não roda calado; usar `takeown /F C:\Windows.old /R /A /D Y`, depois `icacls C:\Windows.old /grant *S-1-5-32-544:F /T /C /Q` e `Remove-Item -Recurse -Force` |
| `C:\$WINDOWS.~BT`, `C:\$WINDOWS.~WS`, `C:\$GetCurrent`, `C:\ESD` | 1 a 10 GB | Automático (mídia e logs do instalador), com o mesmo `takeown`/`icacls` |
| `C:\Windows\SoftwareDistribution\Download` | 1 a 5 GB | Automático: `Stop-Service wuauserv,bits`, apagar, `Start-Service` |
| `Delete-DeliveryOptimizationCache -Force` | variável | Automático |
| `C:\Windows\Panther`, `C:\Windows\Logs\CBS\*.cab`, `C:\ProgramData\Microsoft\Windows\WER\*` | 0,5 a 2 GB | Automático |
| `DISM /Online /Cleanup-Image /StartComponentCleanup` | 1 a 5 GB | Automático, em segundo plano (até 10 min). `/ResetBase` só se o usuário aceitar perder a desinstalação de atualizações |

## 2. O que a atualização costuma religar (conferir e reaplicar)
- **Hibernação:** `powercfg /a`; se "Hibernar" voltou, `powercfg /h off`.
- **Widgets/feed do MSN:** se os pacotes `MicrosoftWindows.Client.WebExperience` ou `Microsoft.StartExperiencesApp` voltaram, removê-los com `Get-AppxPackage -Name <n> | Remove-AppxPackage` (um nome por chamada; a política em `Dsh` é protegida até do admin). `TaskbarDa=0` em `HKCU\...\Explorer\Advanced`.
- **Edge:** `HKLM\SOFTWARE\Policies\Microsoft\Edge` `StartupBoostEnabled=0`, `BackgroundModeEnabled=0`, e a entrada `MicrosoftEdgeAutoLaunch_*` desabilitada.
- **Apps removidos:** conferir se voltou algum app de `debloat.md` (lista "Já removidos") e removê-lo de novo.
- **Telemetria:** rodar `scripts/telemetria.ps1` de novo (a atualização religa serviços e tarefas).
- **Itens de inicialização e serviços** da lista em `inicializacao.md`: conferir se continuam desligados.

## 3. Relatar
GB livres antes/depois por item; o que ficou para o usuário decidir (Windows.old).
