# Telemetria desligada (Windows e apps)

Aplicar com `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/telemetria.ps1`, como admin. O script é
idempotente e imprime `ok`/`ja`/`FALHOU` por item. Ele cria um **ponto de restauração** antes
(`-SemPontoRestauracao` pula) e grava cada mudança no registro de ajustes do PC: `scripts/desfazer.ps1 -Lote <lote>`
volta tudo (o lote sai na última linha).

## Extras de privacidade e IA (perguntar antes, um por um)
`telemetria.ps1 -Listar` mostra o estado de cada um sem mudar nada; `-Extras Copilot,Recall` aplica a base mais os
escolhidos.
| Extra | O que muda | Observação |
|---|---|---|
| `AutoLoggers` | `Start=0` nos registros de diagnóstico que rodam desde o boot (DiagTrack-Listener, SQMLogger, AppModel, CloudExperienceHostOobe, DataMarket, Cellcore, LwtNetLog, WiFiSession), só os que existem | `DiagLog` e `WdiContextLog` ficam de propósito (diagnóstico de problemas) |
| `Copilot` | política `TurnOffWindowsCopilot` (máquina e usuário), botão escondido | |
| `Recall` | `WindowsAI`: sem análise de dados, sem Recall, sem instantâneos, sem Click to Do | só build 26100+ |
| `BuscaNuvem` | Cortana, busca na nuvem e na web pela caixa do Iniciar, sugestões | a busca local continua |
| `OtimizacaoEntrega` | `DODownloadMode=0` (baixa só da Microsoft, sem P2P) | o Windows Update continua |
| `ConteudoSugerido` | `ContentDeliveryManager`: dicas, apps sugeridos e instalação silenciosa deles | só a conta atual |

**Reaplicar** depois de atualização grande do Windows e depois de cada atualização do driver AMD.

## O que ele desliga
- **Windows (máquina, por política):** `AllowTelemetry=0` (no Pro vira "obrigatório", o mínimo possível),
  notificações de feedback, nome do aparelho na telemetria, coleta de logs de diagnóstico, OneSettings, CEIP
  (`SQMClient`), telemetria de compatibilidade (`AITEnable=0`, `DisableInventory=1`), histórico de atividades, ID de
  publicidade, experiências personalizadas, dados extras do relatório de erros, personalização de digitação e escrita
  à tinta.
- **Windows (usuário atual):** ID de publicidade, experiências personalizadas, frequência de feedback = nunca, coleta
  de digitação/tinta/contatos, rastreio de apps abertos no Iniciar.
- **Serviços desabilitados:** `DiagTrack` (telemetria), `dmwappushservice`, `InventorySvc`.
- **Tarefas agendadas desabilitadas:** Compatibility Appraiser (e Exp), ProgramDataUpdater, MareBackup,
  Autochk\Proxy, CEIP Consolidator e UsbCeip, Device Information (Device, Device User), DiskDiagnosticDataCollector,
  Feedback\Siuf (DmClient, DmClientOnScenarioDownload), MapsToastTask, PI\Sqm-Tasks, SustainabilityTelemetry, WER
  QueueReporting.
- **Apps:** Edge (`MetricsReportingEnabled`, `DiagnosticData`, `PersonalizationReportingEnabled` = 0); Visual
  Studio/Build Tools (`SQM OptIn=0`, sem diálogo de feedback); variáveis de usuário `DOTNET_CLI_TELEMETRY_OPTOUT`,
  `POWERSHELL_TELEMETRY_OPTOUT` e `VSCODE_TELEMETRY_OPTOUT` = 1; VS Code `telemetry.telemetryLevel: off` (só
  acrescenta, com backup `settings.json.bak-<data>`); **AMD**: desabilita a tarefa `AMDInstallLauncher`
  (`InstallManagerApp.exe /InstallAUEP`, que instalaria o AMD User Experience Program) e apaga o `AUEP64.msi` copiado
  em `C:\Program Files\AMD\CNext\CNext`.

## O que fica de propósito (não desligar)
- **Windows Update, Defender, `Secure-Boot-Update`** (segurança).
- **Relatório de erros local** (`WerSvc` manual, dumps locais): os dumps servem de diagnóstico de tela azul. Só o
  envio de dados extras está desligado.
- `PcaSvc`, `PcaPatchDbTask`, `SdbinstMergeDbTask`, `StartupAppTask`: compatibilidade e impacto na inicialização, sem
  coleta para fora.
- Updaters de programas instalados (Google Updater, updaters de fabricante): atualização, não telemetria.
- **Chrome:** política de métricas não aplicada (deixa o aviso "gerenciado pela organização"); só se o usuário pedir.
- O que vale para a máquina inteira (políticas HKLM, serviços, tarefas) também vale para as outras contas do PC; isso
  não quebra nada lá. Os itens HKCU são só da conta que rodou o script.

## Armadilha
Função auxiliar chamada `Rv` colidiu com o alias `rv` (`Remove-Variable`); por isso o script usa `Definir-Valor`,
`Desligar-Servico` e `Desligar-Tarefa` (R2).
