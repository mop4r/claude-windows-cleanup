<#
.SYNOPSIS
  Lista tudo o que sobe com o Windows lendo o registro direto, e desliga com desfazer.

.DESCRIPTION
  Fontes: Run e RunOnce de HKCU e HKLM, as de 32 bits (WOW6432Node), as Run de politica, as
  duas pastas Inicializar e os startupTask de apps da Store. Com -Tudo, tambem servicos
  automaticos de terceiros e tarefas agendadas de terceiros com gatilho de logon ou de boot.
  O Win32_StartupCommand NAO serve: nao lista a Run de 32 bits da HKLM (um painel de periferico escapou assim).

  Estado vem do mesmo lugar que o Gerenciador de Tarefas usa (StartupApproved\Run, Run32 e
  StartupFolder; State do startupTask). Desligar escreve ali, sem apagar a entrada: atualizacao
  do app nao religa, e o desfazer volta (scripts\desfazer.ps1).

.EXAMPLE
  inicializacao.ps1                         # lista
  inicializacao.ps1 -Tudo                   # mais servicos e tarefas de terceiros
  inicializacao.ps1 -Desligar 'HKLM\Run32|PainelPeriferico','Servico|AppUpdater' -Parar
  inicializacao.ps1 -Json

.OUTPUTS
  0 = ok; 1 = algum desligamento falhou ou o Id nao existe; 2 = desligar sem administrador
  (so para HKLM, servico e tarefa); 3 = ponto de restauracao nao criado.
#>
[CmdletBinding()]
param(
  [switch]$Tudo,
  [switch]$Json,
  # Ids da lista (coluna Id) a desligar.
  [ValidateCount(1, 50)][string[]]$Desligar,
  # Com -Desligar: tambem para o servico agora.
  [switch]$Parar,
  [switch]$SemPontoRestauracao
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force
if ($Desligar) { $Tudo = [switch]$true }   # o Id pode ser de servico ou tarefa

$aprov = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
$fontesRun = @(
  @{ F = 'HKCU\Run'; K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; A = "HKCU:\$aprov\Run" }
  @{ F = 'HKCU\Run32'; K = 'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; A = "HKCU:\$aprov\Run32" }
  @{ F = 'HKCU\RunOnce'; K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'; A = $null }
  @{ F = 'HKLM\Run'; K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; A = "HKLM:\$aprov\Run" }
  @{ F = 'HKLM\Run32'; K = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; A = "HKLM:\$aprov\Run32" }
  @{ F = 'HKLM\RunOnce'; K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'; A = $null }
  @{ F = 'HKLM\RunOnce32'; K = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce'; A = $null }
  @{ F = 'HKCU\Politica'; K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run'; A = $null }
  @{ F = 'HKLM\Politica'; K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run'; A = $null }
)
$fontesPasta = @(
  @{ F = 'Pasta\Usuario'; P = [Environment]::GetFolderPath('Startup'); A = "HKCU:\$aprov\StartupFolder" }
  @{ F = 'Pasta\Todos'; P = [Environment]::GetFolderPath('CommonStartup'); A = "HKLM:\$aprov\StartupFolder" }
)
$raizStoreTask = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'

# Caminhos dos processos vivos, para a coluna Rodando.
$vivos = @{}
foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
  try { if ($p.Path) { $vivos[$p.Path.ToLowerInvariant()] = $true } } catch { }
}

function Get-ExeDoComando([string]$Comando) {
  if (-not $Comando) { return $null }
  $c = [Environment]::ExpandEnvironmentVariables($Comando.Trim())
  if ($c -match '^"([^"]+)"') { return $Matches[1] }
  if ($c -match '^(.+?\.(exe|cmd|bat|vbs|ps1))(\s|$)') { return $Matches[1] }
  return ($c -split '\s+')[0]
}

function Test-Rodando([string]$Exe) {
  if (-not $Exe) { return $false }
  return $vivos.ContainsKey($Exe.ToLowerInvariant())
}

# Comando para mostrar: sem segredo aparente e curto.
function Format-Comando([string]$Comando) {
  if (-not $Comando) { return '' }
  $c = $Comando -replace '(?i)((?:token|key|senha|password|passwd|secret|pwd|auth)[\w-]*["'']?\s*[=:\s]\s*["'']?)[^\s"'']+', '$1***'
  if ($c.Length -gt 140) { $c = $c.Substring(0, 137) + '...' }
  return $c
}

# Estado pelo StartupApproved: sem entrada = ligado; 1o byte impar (03, 07...) = desligado.
function Get-EstadoAprovado([string]$ChaveAprov, [string]$Nome) {
  if (-not $ChaveAprov) { return 'ligado' }
  $v = Read-ValorRegistro $ChaveAprov $Nome
  if (-not $v.Existe -or $v.Tipo -ne 'Binary') { return 'ligado' }
  $b = [Convert]::FromBase64String($v.Valor)
  if ($b.Length -gt 0 -and ($b[0] -band 1)) { return 'desligado' }
  return 'ligado'
}

function New-Entrada($Fonte, $Nome, $Estado, $Rodando, $Comando, $Desligar) {
  [pscustomobject]@{
    Id = "$Fonte|$Nome"; Fonte = $Fonte; Nome = $Nome; Estado = $Estado; Rodando = [bool]$Rodando
    Comando = (Format-Comando $Comando); _desligar = $Desligar
  }
}

$entradas = New-Object System.Collections.Generic.List[object]

foreach ($f in $fontesRun) {
  if (-not (Test-Path -LiteralPath $f.K)) { continue }
  $k = Get-Item -LiteralPath $f.K
  foreach ($n in $k.GetValueNames()) {
    if (-not $n) { continue }
    $cmd = [string]$k.GetValue($n, $null, 'DoNotExpandEnvironmentNames')
    $estado = if ($f.A) { Get-EstadoAprovado $f.A $n } elseif ($f.F -like '*RunOnce*') { 'uma vez' } else { 'politica' }
    $acao = if ($f.A) { @{ Tipo = 'Aprovado'; Chave = $f.A; Nome = $n } } else { $null }
    $entradas.Add((New-Entrada $f.F $n $estado (Test-Rodando (Get-ExeDoComando $cmd)) $cmd $acao))
  }
}

$shell = New-Object -ComObject WScript.Shell
foreach ($f in $fontesPasta) {
  if (-not $f.P -or -not (Test-Path -LiteralPath $f.P)) { continue }
  foreach ($arq in Get-ChildItem -LiteralPath $f.P -File -Force -ErrorAction SilentlyContinue) {
    if ($arq.Name -eq 'desktop.ini') { continue }
    $alvo = $arq.FullName
    if ($arq.Extension -eq '.lnk') {
      try { $l = $shell.CreateShortcut($arq.FullName); $alvo = ('"{0}" {1}' -f $l.TargetPath, $l.Arguments).Trim() } catch { }
    }
    $entradas.Add((New-Entrada $f.F $arq.Name (Get-EstadoAprovado $f.A $arq.Name) (Test-Rodando (Get-ExeDoComando $alvo)) $alvo @{ Tipo = 'Aprovado'; Chave = $f.A; Nome = $arq.Name }))
  }
}

# startupTask de apps da Store (manifesto do pacote + State no registro do usuario).
# State: 0 desligado, 1 desligado pelo usuario, 2 ligado, 3 desligado por politica, 4 ligado por politica.
foreach ($pkg in Get-AppxPackage -ErrorAction SilentlyContinue) {
  if (-not $pkg.InstallLocation) { continue }
  $man = Join-Path $pkg.InstallLocation 'AppxManifest.xml'
  try {
    if (-not (Test-Path -LiteralPath $man) -or (Get-Item -LiteralPath $man).Length -gt 5MB) { continue }
    $txt = [IO.File]::ReadAllText($man)
  } catch { continue }
  if ($txt -notmatch 'StartupTask') { continue }
  foreach ($m in [regex]::Matches($txt, '<(?:\w+:)?StartupTask\b([^>]*)>')) {
    $attr = $m.Groups[1].Value
    if ($attr -notmatch 'TaskId="([^"]{1,200})"') { continue }
    $taskId = $Matches[1]
    $padrao = $attr -match 'Enabled="true"'
    $st = Read-ValorRegistro "$raizStoreTask\$($pkg.PackageFamilyName)\$taskId" 'State'
    $estado = if (-not $st.Existe) { if ($padrao) { 'ligado (padrao)' } else { 'desligado (padrao)' } }
              elseif ([int]$st.Valor -in 2, 4) { 'ligado' } else { 'desligado' }
    $rodando = $false
    $raizPkg = $pkg.InstallLocation.ToLowerInvariant()
    foreach ($caminho in $vivos.Keys) { if ($caminho.StartsWith($raizPkg)) { $rodando = $true; break } }
    $entradas.Add((New-Entrada 'Store' "$($pkg.PackageFamilyName)!$taskId" $estado $rodando $pkg.Name @{
          Tipo = 'Store'; Chave = "$raizStoreTask\$($pkg.PackageFamilyName)\$taskId" }))
  }
}

if ($Tudo) {
  foreach ($s in Get-CimInstance Win32_Service -Filter "StartMode='Auto'" -OperationTimeoutSec 60) {
    $exe = Get-ExeDoComando $s.PathName
    if ($exe -match '\\Windows\\(System32|SysWOW64)\\') { continue }
    $empresa = ''
    try { if ($exe -and (Test-Path -LiteralPath $exe)) { $empresa = (Get-Item -LiteralPath $exe).VersionInfo.CompanyName } } catch { }
    if ($empresa -match 'Microsoft') { continue }
    $entradas.Add((New-Entrada 'Servico' $s.Name $(if ($s.State -eq 'Running') { 'automatico' } else { 'automatico (parado)' }) ($s.State -eq 'Running') $s.PathName @{ Tipo = 'Servico'; Nome = $s.Name }))
  }
  foreach ($t in Get-ScheduledTask -ErrorAction SilentlyContinue) {
    if ($t.TaskPath -like '\Microsoft\*' -or $t.State -eq 'Disabled') { continue }
    $gatilhos = @($t.Triggers | ForEach-Object { $_.CimClass.CimClassName })
    if (-not ($gatilhos -match 'Logon|Boot')) { continue }
    $acao = @($t.Actions | Select-Object -First 1)
    $cmd = if ($acao -and ($acao[0].PSObject.Properties.Name -contains 'Execute')) { "$($acao[0].Execute) $($acao[0].Arguments)" } else { '' }
    $entradas.Add((New-Entrada 'Tarefa' "$($t.TaskPath)$($t.TaskName)" 'ligado' $false $cmd @{ Tipo = 'Tarefa'; Caminho = $t.TaskPath; Nome = $t.TaskName }))
  }
}

if (-not $Desligar) {
  $visivel = $entradas | Sort-Object Fonte, Nome | Select-Object Id, Estado, Rodando, Comando
  if ($Json) { $visivel | ConvertTo-Json -Depth 3 } else { $visivel | Format-Table -AutoSize -Wrap | Out-String -Width 250 }
  exit 0
}

# ---- desligar
$porId = @{}
foreach ($e in $entradas) { $porId[$e.Id.ToLowerInvariant()] = $e }
$alvos = foreach ($d in $Desligar) {
  $e = $porId[$d.ToLowerInvariant()]
  if (-not $e) { Write-Output "FALHOU  Id nao encontrado na lista: $d (rode sem -Desligar e copie a coluna Id)"; exit 1 }
  if (-not $e._desligar) { Write-Output "FALHOU  $d nao tem interruptor ($($e.Estado)): so apagando a entrada, e isso se pergunta ao usuario"; exit 1 }
  $e
}
$precisaAdmin = @($alvos | Where-Object { $_.Id -like 'HKLM*' -or $_.Id -like 'Pasta\Todos*' -or $_.Fonte -in 'Servico', 'Tarefa' }).Count -gt 0
if ($precisaAdmin -and -not (Test-Admin)) { Write-Output 'FALHOU  desligar entrada de HKLM, servico ou tarefa precisa de administrador'; exit 2 }

$ponto = $null
if (-not $SemPontoRestauracao) {
  if (-not (Test-Admin)) { Write-Output 'FALHOU  ponto de restauracao precisa de administrador (ou -SemPontoRestauracao)'; exit 3 }
  try { $ponto = New-PontoRestauracao -Descricao "limpeza-windows: inicializacao ($(@($alvos).Count) item)"; Write-Output "ok      ponto de restauracao $ponto" }
  catch { Write-Output "FALHOU  ponto de restauracao: $($_.Exception.Message)"; exit 3 }
}
$desc = 'inicializacao: desligar ' + (($alvos | ForEach-Object { $_.Id }) -join ', ')
if ($desc.Length -gt 200) { $desc = $desc.Substring(0, 197) + '...' }
$lote = New-LoteAjuste -Descricao $desc -PontoRestauracao $ponto

$falhou = $false
foreach ($e in $alvos) {
  $d = $e._desligar
  switch ($d.Tipo) {
    'Aprovado' {
      # 03 00 00 00 + FILETIME de agora: o mesmo que o Gerenciador de Tarefas grava ao desabilitar.
      $valor = [byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes((Get-Date).ToFileTimeUtc()))
      if ($e.Estado -eq 'desligado') { $r = "ja      $($e.Id)" } else { $r = Set-RegistroAjuste -Lote $lote -Chave $d.Chave -Nome $d.Nome -Valor $valor -Tipo Binary }
    }
    'Store' { $r = Set-RegistroAjuste -Lote $lote -Chave $d.Chave -Nome 'State' -Valor 1 }
    'Servico' { $r = Set-ServicoAjuste -Lote $lote -Nome $d.Nome -Inicio Manual -Parar:$Parar }
    'Tarefa' { $r = Set-TarefaAjuste -Lote $lote -Caminho $d.Caminho -Nome $d.Nome -Habilitada $false }
  }
  Write-Output $r
  if ($r -match '^FALHOU') { $falhou = $true }
}
Write-Output "lote $lote  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhou) { exit 1 }
exit 0
