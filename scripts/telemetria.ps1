<#
.SYNOPSIS
  Desliga telemetria desnecessaria do Windows e de apps (idempotente; reaplicar apos atualizacao grande).

.DESCRIPTION
  Base (sempre): o conjunto descrito em references/telemetria.md.
  Mantem Windows Update, Defender, Secure Boot e relatorio de erros LOCAL (dumps de tela azul servem de diagnostico).

  Extras (so quando o usuario escolher, um por um; ver references/catalogo-ajustes.md):
    AutoLoggers        registros de diagnostico que rodam desde o boot (DiagLog e WdiContextLog ficam)
    Copilot            Copilot do Windows e o botao dele
    Recall             Recall e Click to Do (so Windows 11 24H2+, build 26100+)
    BuscaNuvem         Cortana, busca na nuvem e na web pela caixa do Iniciar
    OtimizacaoEntrega  baixar atualizacoes de outros PCs (P2P) desligado; Windows Update continua
    ConteudoSugerido   apps e dicas sugeridas, instalacao silenciosa de apps sugeridos

  Antes de mudar, cria um ponto de restauracao; cada mudanca entra no registro de ajustes do PC
  (desfazer com scripts\desfazer.ps1 -Lote <lote>).

.EXAMPLE
  telemetria.ps1                         # base
  telemetria.ps1 -Listar                 # estado de cada extra, sem mudar nada
  telemetria.ps1 -Extras Copilot,Recall  # base + extras escolhidos

.OUTPUTS
  0 = ok; 1 = algum item FALHOU; 2 = sem administrador; 3 = ponto de restauracao nao criado.
#>
[CmdletBinding()]
param(
  [switch]$Listar,
  [ValidateSet('AutoLoggers', 'Copilot', 'Recall', 'BuscaNuvem', 'OtimizacaoEntrega', 'ConteudoSugerido')][string[]]$Extras,
  [switch]$SemPontoRestauracao
)
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

$build = [Environment]::OSVersion.Version.Build
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft'
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$autologger = 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger'

# Cada item: K chave, N nome, V valor, T tipo (DWord se omitido), SoSeExistir (nao cria a chave).
$catalogo = [ordered]@{
  AutoLoggers = @{
    Condicao = { $true }; Motivo = ''
    Itens = @('DiagTrack-Listener', 'SQMLogger', 'AppModel', 'CloudExperienceHostOobe', 'DataMarket', 'Cellcore', 'LwtNetLog', 'WiFiSession' |
        ForEach-Object { @{ K = "$autologger\$_"; N = 'Start'; V = 0; SoSeExistir = $true } })
  }
  Copilot = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\WindowsCopilot"; N = 'TurnOffWindowsCopilot'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; V = 1 }
      @{ K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; N = 'ShowCopilotButton'; V = 0 }
    )
  }
  Recall = @{
    Condicao = { $build -ge 26100 }; Motivo = 'so Windows 11 24H2+ (build 26100+)'
    Itens = @(
      @{ K = "$pol\Windows\WindowsAI"; N = 'DisableAIDataAnalysis'; V = 1 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'AllowRecallEnablement'; V = 0 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'TurnOffSavingSnapshots'; V = 1 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'DisableClickToDo'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableClickToDo'; V = 1 }
    )
  }
  BuscaNuvem = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\Windows Search"; N = 'AllowCortana'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'AllowCloudSearch'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'ConnectedSearchUseWeb'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'DisableWebSearch'; V = 1 }
      @{ K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; N = 'BingSearchEnabled'; V = 0 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; V = 1 }
    )
  }
  OtimizacaoEntrega = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Windows\DeliveryOptimization"; N = 'DODownloadMode'; V = 0 })
  }
  ConteudoSugerido = @{
    Condicao = { $true }; Motivo = ''
    Itens = @('SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
      'SubscribedContent-353698Enabled', 'SystemPaneSuggestionsEnabled', 'SilentInstalledAppsEnabled' |
        ForEach-Object { @{ K = $cdm; N = $_; V = 0 } })
  }
}

function Test-ItemAplicavel($It) { -not $It.SoSeExistir -or (Test-Path -LiteralPath $It.K) }

if ($Listar) {
  foreach ($nome in $catalogo.Keys) {
    $e = $catalogo[$nome]
    if (-not (& $e.Condicao)) { "{0,-18} nao se aplica: {1}" -f $nome, $e.Motivo; continue }
    $aplic = @($e.Itens | Where-Object { Test-ItemAplicavel $_ })
    $feitos = @($aplic | Where-Object {
        $v = Read-ValorRegistro $_.K $_.N
        $v.Existe -and $v.Tipo -eq 'DWord' -and [int64]$v.Valor -eq [int64]$_.V
      }).Count
    $estado = if (-not $aplic.Count) { 'nada neste PC' } elseif ($feitos -eq $aplic.Count) { 'aplicado' } elseif ($feitos) { "parcial ($feitos de $($aplic.Count))" } else { 'nao aplicado' }
    "{0,-18} {1}" -f $nome, $estado
  }
  exit 0
}

if (-not (Test-Admin)) { 'FALHOU  precisa de PowerShell como administrador'; exit 2 }
$ponto = $null
if (-not $SemPontoRestauracao) {
  try { $ponto = New-PontoRestauracao -Descricao 'limpeza-windows: antes da telemetria'; "ok      ponto de restauracao $ponto" }
  catch { "FALHOU  ponto de restauracao: $($_.Exception.Message) (nada foi mudado; -SemPontoRestauracao para seguir sem)"; exit 3 }
}
$desc = 'telemetria: base' + $(if ($Extras) { ' + ' + ($Extras -join ', ') } else { '' })
$lote = New-LoteAjuste -Descricao $desc -PontoRestauracao $ponto
$saidas = New-Object System.Collections.Generic.List[string]
function Out-Linha([string]$t) { $saidas.Add($t); $t }
function Definir-Valor($chave, $nome, $valor, $tipo = 'DWord') { Out-Linha (Set-RegistroAjuste -Lote $lote -Chave $chave -Nome $nome -Valor $valor -Tipo $tipo) }
function Desligar-Servico($nome) { Out-Linha (Set-ServicoAjuste -Lote $lote -Nome $nome -Inicio Desativado -Parar) }
function Desligar-Tarefa($caminho, $nome) { Out-Linha (Set-TarefaAjuste -Lote $lote -Caminho $caminho -Nome $nome -Habilitada $false) }

"== Windows: diagnostico e coleta (maquina)"
Definir-Valor "$pol\Windows\DataCollection" AllowTelemetry 0
Definir-Valor "$pol\Windows\DataCollection" DoNotShowFeedbackNotifications 1
Definir-Valor "$pol\Windows\DataCollection" AllowDeviceNameInTelemetry 0
Definir-Valor "$pol\Windows\DataCollection" LimitDiagnosticLogCollection 1
Definir-Valor "$pol\Windows\DataCollection" DisableOneSettingsDownloads 1
Definir-Valor "$pol\SQMClient\Windows" CEIPEnable 0
Definir-Valor "$pol\Windows\AppCompat" AITEnable 0
Definir-Valor "$pol\Windows\AppCompat" DisableInventory 1
Definir-Valor "$pol\Windows\System" PublishUserActivities 0
Definir-Valor "$pol\Windows\System" UploadUserActivities 0
Definir-Valor "$pol\Windows\AdvertisingInfo" DisabledByGroupPolicy 1
Definir-Valor "$pol\Windows\CloudContent" DisableTailoredExperiencesWithDiagnosticData 1
Definir-Valor "$pol\Windows\Windows Error Reporting" DontSendAdditionalData 1
Definir-Valor "$pol\InputPersonalization" AllowInputPersonalization 0

"== Windows: privacidade (usuario atual)"
Definir-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' Enabled 0
Definir-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' TailoredExperiencesWithDiagnosticDataEnabled 0
Definir-Valor 'HKCU:\Software\Microsoft\Siuf\Rules' NumberOfSIUFInPeriod 0
Definir-Valor 'HKCU:\Software\Microsoft\InputPersonalization' RestrictImplicitTextCollection 1
Definir-Valor 'HKCU:\Software\Microsoft\InputPersonalization' RestrictImplicitInkCollection 1
Definir-Valor 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' HarvestContacts 0
Definir-Valor 'HKCU:\Software\Microsoft\Personalization\Settings' AcceptedPrivacyPolicy 0
Definir-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' Start_TrackProgs 0

"== Servicos"
Desligar-Servico DiagTrack          # Experiencias do Usuario Conectado e Telemetria
Desligar-Servico dmwappushservice   # roteamento de mensagens push de telemetria
Desligar-Servico InventorySvc       # inventario e avaliacao de compatibilidade

"== Tarefas agendadas de coleta"
Desligar-Tarefa '\Microsoft\Windows\Application Experience\' 'Microsoft Compatibility Appraiser'
Desligar-Tarefa '\Microsoft\Windows\Application Experience\' 'Microsoft Compatibility Appraiser Exp'
Desligar-Tarefa '\Microsoft\Windows\Application Experience\' 'ProgramDataUpdater'
Desligar-Tarefa '\Microsoft\Windows\Application Experience\' 'MareBackup'
Desligar-Tarefa '\Microsoft\Windows\Autochk\' 'Proxy'
Desligar-Tarefa '\Microsoft\Windows\Customer Experience Improvement Program\' 'Consolidator'
Desligar-Tarefa '\Microsoft\Windows\Customer Experience Improvement Program\' 'UsbCeip'
Desligar-Tarefa '\Microsoft\Windows\Device Information\' 'Device'
Desligar-Tarefa '\Microsoft\Windows\Device Information\' 'Device User'
Desligar-Tarefa '\Microsoft\Windows\DiskDiagnostic\' 'Microsoft-Windows-DiskDiagnosticDataCollector'
Desligar-Tarefa '\Microsoft\Windows\Feedback\Siuf\' 'DmClient'
Desligar-Tarefa '\Microsoft\Windows\Feedback\Siuf\' 'DmClientOnScenarioDownload'
Desligar-Tarefa '\Microsoft\Windows\Maps\' 'MapsToastTask'
Desligar-Tarefa '\Microsoft\Windows\PI\' 'Sqm-Tasks'
Desligar-Tarefa '\Microsoft\Windows\Sustainability\' 'SustainabilityTelemetry'
Desligar-Tarefa '\Microsoft\Windows\Windows Error Reporting\' 'QueueReporting'

"== Apps"
Definir-Valor "$pol\Edge" MetricsReportingEnabled 0
Definir-Valor "$pol\Edge" DiagnosticData 0
Definir-Valor "$pol\Edge" PersonalizationReportingEnabled 0
Definir-Valor "$pol\VisualStudio\SQM" OptIn 0
Definir-Valor "$pol\VisualStudio\Feedback" DisableFeedbackDialog 1
foreach ($v in 'DOTNET_CLI_TELEMETRY_OPTOUT', 'POWERSHELL_TELEMETRY_OPTOUT', 'VSCODE_TELEMETRY_OPTOUT') {
  if ([Environment]::GetEnvironmentVariable($v, 'User') -eq '1') { "ja      variavel de usuario $v=1" }
  else { [Environment]::SetEnvironmentVariable($v, '1', 'User'); "ok      variavel de usuario $v=1" }
}
# AMD: o instalador do Adrenalin copia o AUEP64.msi (User Experience Program = telemetria) e agenda
# a tarefa AMDInstallLauncher (InstallManagerApp.exe /InstallAUEP) para instalar no proximo logon
Get-ScheduledTask | Where-Object { $_.TaskName -match '^AMDInstallLauncher$|AUEP' } | ForEach-Object { Desligar-Tarefa $_.TaskPath $_.TaskName }
Remove-Item 'C:\Program Files\AMD\CNext\CNext\AUEP64.msi' -Force -ErrorAction SilentlyContinue
$auep = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties.Name -contains 'DisplayName' -and $_.DisplayName -match 'User Experience Program' }
if ($auep) { "ATENCAO: AMD User Experience Program instalado ($($auep.DisplayName)); desinstalar: $($auep.UninstallString)" }

# VS Code: telemetry.telemetryLevel = off (settings.json e JSON com comentarios: so acrescenta se faltar, com copia antes)
$vs = "$env:APPDATA\Code\User\settings.json"
if (Test-Path $vs) {
  $txt = Get-Content $vs -Raw
  if ($txt -notmatch '"telemetry\.telemetryLevel"') {
    Copy-Item $vs ("$vs.bak-{0:yyyyMMdd}" -f (Get-Date)) -Force
    $novo = $txt -replace '^\s*\{', "{`n    `"telemetry.telemetryLevel`": `"off`","
    [IO.File]::WriteAllText($vs, $novo, (New-Object Text.UTF8Encoding $false)); "ok      VS Code telemetry.telemetryLevel=off"
  } else { "ja      VS Code: telemetry.telemetryLevel ja definido" }
}

foreach ($nome in $Extras) {
  $e = $catalogo[$nome]
  "== Extra: $nome"
  if (-not (& $e.Condicao)) { Out-Linha "pulado  $nome nao se aplica: $($e.Motivo)"; continue }
  foreach ($it in $e.Itens) {
    if (-not (Test-ItemAplicavel $it)) { "nao ha  $($it.K)"; continue }
    $tipo = if ($it.T) { $it.T } else { 'DWord' }
    Definir-Valor $it.K $it.N $it.V $tipo
  }
}

$falhas = @($saidas | Where-Object { $_ -match '^FALHOU' }).Count
"fim: lote $lote, $falhas falha(s)  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhas) { exit 1 }
exit 0
