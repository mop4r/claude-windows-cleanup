<#
.SYNOPSIS
  Desliga telemetria desnecessaria do Windows e de apps (idempotente; reaplicar apos atualizacao grande).

.DESCRIPTION
  Base (sempre): o conjunto descrito em references/telemetria.md.
  Mantem Windows Update, Defender, Secure Boot e relatorio de erros LOCAL (dumps de tela azul servem de diagnostico).

  Extras (so quando o usuario escolher, um por um; ver references/catalogo-ajustes.md):
    AutoLoggers              registros de diagnostico que rodam desde o boot (DiagLog e WdiContextLog ficam)
    Copilot                  Copilot do Windows, app e botao na barra
    Recall                   Recall e Click to Do (so Windows 11 24H2+, build 26100+)
    BuscaNuvem               Cortana, busca na nuvem e na web pela caixa do Iniciar
    OtimizacaoEntrega        baixar atualizacoes de outros PCs (P2P) desligado; Windows Update continua
    ConteudoSugerido         apps e dicas sugeridas, instalacao silenciosa e dicas online
    Spotlight                fundo do Spotlight na tela de bloqueio e icone na area de trabalho
    IAApps                   recursos de IA no Bloco de Notas e no Paint
    AgenteConfiguracoes      agente de IA nas Configuracoes (so Windows 11 24H2+, build 26100+)
    AreaTransferenciaNuvem   sincronizacao da area de transferencia e mensagens entre dispositivos
    HistoricoAtividades      linha do tempo e envio do historico de atividades
    SincronizarConfiguracoes sincronizacao de tema, navegador, senhas e preferencias na conta Microsoft
    Fala                     reconhecimento de fala online e lista de idiomas para sites
    CameraBloqueio           camera na tela de bloqueio
    TelemetriaApps           telemetria do Office, NVIDIA e MRT (so se instalados)
    PermissoesApps           nega acesso de apps a diagnostico, conta e IA generativa
    Proximidade              compartilhamento por proximidade entre dispositivos

  Antes de mudar, cria um ponto de restauracao; cada mudanca entra no registro de ajustes do PC
  (desfazer com scripts\desfazer.ps1 -Lote <lote>).

.EXAMPLE
  telemetria.ps1                         # base
  telemetria.ps1 -Listar                 # estado de cada extra, sem mudar nada
  telemetria.ps1 -Simular                # mostra o que mudaria, sem mudar nada
  telemetria.ps1 -Extras Copilot,Recall  # base + extras escolhidos

.OUTPUTS
  0 = ok; 1 = algum item FALHOU; 2 = sem administrador; 3 = ponto de restauracao nao criado.
#>
[CmdletBinding()]
param(
  [switch]$Listar,
  # Lista de extras ("A,B" ou A,B); conferida contra o catalogo em Resolve-NomesExtras.
  [string[]]$Extras,
  [switch]$Simular,
  [switch]$SemPontoRestauracao,
  [switch]$MesmoGerenciado
)
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force
$catalogo = & (Join-Path $PSScriptRoot 'lib\CatalogoTelemetria.ps1')
try { $Extras = @(Resolve-NomesExtras -Catalogo $catalogo -Nomes $Extras) }
catch { "FALHOU  $($_.Exception.Message)"; exit 1 }

$pcGerenciado = Get-PcGerenciado
if ($pcGerenciado.Gerenciado) {
  "AVISO   PC gerenciado ($($pcGerenciado.Motivos -join ', ')): politicas HKLM podem ser sobrescritas ou conflitar com as da empresa"
}
$pularPoliticas = ($pcGerenciado.Gerenciado -and -not $MesmoGerenciado)

if ($Listar) {
  Get-EstadoExtras -Catalogo $catalogo
  exit 0
}

$pol = 'HKLM:\SOFTWARE\Policies\Microsoft'
$lote = $null
if (-not $Simular) {
  if (-not (Test-Admin)) { 'FALHOU  precisa de PowerShell como administrador'; exit 2 }
  $ponto = $null
  if (-not $SemPontoRestauracao) {
    try { $ponto = New-PontoRestauracao -Descricao 'limpeza-windows: antes da telemetria'; "ok      ponto de restauracao $ponto" }
    catch { "FALHOU  ponto de restauracao: $($_.Exception.Message) (nada foi mudado; -SemPontoRestauracao para seguir sem)"; exit 3 }
  }
  $desc = 'telemetria: base' + $(if ($Extras) { ' + ' + ($Extras -join ', ') } else { '' })
  $lote = New-LoteAjuste -Descricao $desc -PontoRestauracao $ponto
}

$saidas = New-Object System.Collections.Generic.List[string]
function Out-Linha([string]$t) { $saidas.Add($t); $t }
function Definir-Valor($chave, $nome, $valor, $tipo = 'DWord') {
  if (Test-PoliticaGerenciada -Chave $chave -PcGerenciado $pcGerenciado.Gerenciado -MesmoGerenciado $MesmoGerenciado) {
    Out-Linha "pulado  $chave\$nome (PC gerenciado)"
    return
  }
  if ($Simular) {
    $v = Read-ValorRegistro $chave $nome
    if ($v.Existe -and $v.Tipo -eq $tipo -and "$($v.Valor)" -eq "$valor") { Out-Linha "ja      $chave\$nome" }
    else {
      $atual = if ($v.Existe) { "$($v.Valor)" } else { '<ausente>' }
      Out-Linha "mudaria $chave\$nome`: $atual -> $valor"
    }
    return
  }
  Out-Linha (Set-RegistroAjuste -Lote $lote -Chave $chave -Nome $nome -Valor $valor -Tipo $tipo)
}
function Remover-Valor($chave, $nome) {
  if (Test-PoliticaGerenciada -Chave $chave -PcGerenciado $pcGerenciado.Gerenciado -MesmoGerenciado $MesmoGerenciado) {
    Out-Linha "pulado  $chave\$nome (PC gerenciado)"
    return
  }
  if ($Simular) {
    $v = Read-ValorRegistro $chave $nome
    if (-not $v.Existe) { Out-Linha "ja      $chave\$nome (ausente)" }
    else { Out-Linha "mudaria $chave\$nome`: $($v.Valor) -> <ausente>" }
    return
  }
  Out-Linha (Remove-RegistroAjuste -Lote $lote -Chave $chave -Nome $nome)
}
function Desligar-Servico($nome) {
  if ($Simular) {
    $svc = Get-Service -Name $nome -ErrorAction SilentlyContinue
    if (-not $svc) { Out-Linha "nao ha  servico $nome"; return }
    $start = (Read-ValorRegistro "HKLM:\SYSTEM\CurrentControlSet\Services\$nome" 'Start').Valor
    if ([int]$start -eq 4 -and $svc.Status -ne 'Running') { Out-Linha "ja      servico $nome (Desativado)" }
    else { Out-Linha "mudaria servico $nome -> Desativado, parado" }
    return
  }
  Out-Linha (Set-ServicoAjuste -Lote $lote -Nome $nome -Inicio Desativado -Parar)
}
function Desligar-Tarefa($caminho, $nome) {
  if ($Simular) {
    $t = Get-ScheduledTask -TaskPath $caminho -TaskName $nome -ErrorAction SilentlyContinue
    if (-not $t) { Out-Linha "nao ha  tarefa $caminho$nome"; return }
    if ($t.State -eq 'Disabled') { Out-Linha "ja      tarefa $caminho$nome" }
    else { Out-Linha "mudaria tarefa $caminho$nome -> desabilitada" }
    return
  }
  Out-Linha (Set-TarefaAjuste -Lote $lote -Caminho $caminho -Nome $nome -Habilitada $false)
}

"== Windows: diagnostico e coleta (maquina)"
Definir-Valor "$pol\Windows\DataCollection" AllowTelemetry 0
Definir-Valor "$pol\Windows\DataCollection" DoNotShowFeedbackNotifications 1
Definir-Valor "$pol\Windows\DataCollection" AllowDeviceNameInTelemetry 0
Definir-Valor "$pol\Windows\DataCollection" LimitDiagnosticLogCollection 1
Definir-Valor "$pol\Windows\DataCollection" DisableOneSettingsDownloads 1
Definir-Valor "$pol\SQMClient\Windows" CEIPEnable 0
Definir-Valor "$pol\AppV\CEIP" CEIPEnable 0
Definir-Valor "$pol\Windows\AppCompat" AITEnable 0
Definir-Valor "$pol\Windows\AppCompat" DisableInventory 1
Definir-Valor "$pol\Windows\System" PublishUserActivities 0
Definir-Valor "$pol\Windows\System" UploadUserActivities 0
Definir-Valor "$pol\Windows\AdvertisingInfo" DisabledByGroupPolicy 1
Definir-Valor 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo' Enabled 0
Definir-Valor "$pol\Windows\CloudContent" DisableTailoredExperiencesWithDiagnosticData 1
Definir-Valor "$pol\Windows\Windows Error Reporting" DontSendAdditionalData 1
Definir-Valor "$pol\InputPersonalization" AllowInputPersonalization 0
Definir-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' DOTNET_CLI_TELEMETRY_OPTOUT '1' 'String'
Definir-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' POWERSHELL_TELEMETRY_OPTOUT '1' 'String'
Remover-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\Ubpm' CriticalMaintenance_UsageDataReporting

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
foreach ($subLog in 'AutoLogger', 'ShutdownLogger') {
  $pastaLog = Join-Path $env:ProgramData "Microsoft\Diagnosis\ETLLogs\$subLog"
  if ($Simular) {
    $dirLog = New-Object IO.DirectoryInfo $pastaLog
    if (-not $dirLog.Exists) { "nao ha  $pastaLog" }
    else {
      # .NET, nunca Get-ChildItem em pasta do sistema (licoes R16b)
      $arqs = @(try { $dirLog.GetFiles('DiagTrack*', [IO.SearchOption]::TopDirectoryOnly) } catch { })
      if ($arqs.Count) { "mudaria apagar $($arqs.Count) arquivo(s) DiagTrack* em $pastaLog" } else { "ja      sem DiagTrack* em $pastaLog" }
    }
  } else {
    Remove-ArquivosDiretos -Pasta $pastaLog -Padrao 'DiagTrack*' | ForEach-Object { Out-Linha $_ }
  }
}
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
  elseif ($Simular) { "mudaria variavel de usuario $v=1" }
  else { [Environment]::SetEnvironmentVariable($v, '1', 'User'); "ok      variavel de usuario $v=1" }
}
Get-ScheduledTask | Where-Object { $_.TaskName -match '^AMDInstallLauncher$|AUEP' } | ForEach-Object { Desligar-Tarefa $_.TaskPath $_.TaskName }
if (-not $Simular) { Remove-Item 'C:\Program Files\AMD\CNext\CNext\AUEP64.msi' -Force -ErrorAction SilentlyContinue }
$auep = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties.Name -contains 'DisplayName' -and $_.DisplayName -match 'User Experience Program' }
if ($auep) { "ATENCAO: AMD User Experience Program instalado ($($auep.DisplayName)); desinstalar: $($auep.UninstallString)" }

$vs = "$env:APPDATA\Code\User\settings.json"
if (Test-Path $vs) {
  $txt = Get-Content $vs -Raw
  if ($txt -notmatch '"telemetry\.telemetryLevel"') {
    if ($Simular) { "mudaria VS Code telemetry.telemetryLevel=off" }
    else {
      Copy-Item $vs ("$vs.bak-{0:yyyyMMdd}" -f (Get-Date)) -Force
      $novo = $txt -replace '^\s*\{', "{`n    `"telemetry.telemetryLevel`": `"off`","
      [IO.File]::WriteAllText($vs, $novo, (New-Object Text.UTF8Encoding $false)); "ok      VS Code telemetry.telemetryLevel=off"
    }
  } else { "ja      VS Code: telemetry.telemetryLevel ja definido" }
}

if ($Extras) {
  Invoke-Extras -Lote $lote -Catalogo $catalogo -Nomes $Extras -Simular:$Simular -PularPoliticasHklm:$pularPoliticas | ForEach-Object { Out-Linha $_ }
}

if ($Simular) { "fim: simulacao (nada foi mudado)"; exit 0 }
$falhas = @($saidas | Where-Object { $_ -match '^FALHOU' }).Count
"fim: lote $lote, $falhas falha(s)  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhas) { exit 1 }
exit 0
