<#
.SYNOPSIS
  Lista processos de desenvolvimento e teste que ficaram orfaos (quem os lancou ja morreu).
  So lista; nunca encerra nada: o encerramento e de quem lancou, por PID.

.DESCRIPTION
  Sobe pela cadeia de pais de cada processo de dev/teste. Se chegar a um pai morto sem passar
  por uma ancora (sessao do Claude, terminal, Explorer, servico, NSSM), o processo esta solto.
  Um PID de pai reaproveitado (pai criado depois do filho) conta como pai morto.

  Classes:
    CERTEZA  vigia de log (`tail`, `grep`, `sed`, `awk`, `cat`) cujo pai imediato morreu: e o que
             sobra quando o TaskStop ou a expiracao do Monitor mata o bash no Windows;
             servidor de dev (`ng serve`, `vite`, `webpack`, `esbuild --service`, `npm start`)
             solto e sem nenhuma porta escutando na arvore dele.
    REVISAR  qualquer outro processo de dev/teste solto ha mais de -MinutosRevisar
             (pode ser trabalho longo de outra sessao: conferir antes de encerrar).
  Opcional: PIDs listados em %LOCALAPPDATA%\apps-locais\*.json (campo "pid" ou "pids") ficam de fora,
  para servidores locais que voce sobe de proposito e quer manter.

.PARAMETER MinutosMinimos
  Ignora processos mais novos que isso (padrao 10).

.PARAMETER MinutosRevisar
  Idade minima para listar um solto da classe REVISAR (padrao 120).

.PARAMETER Json
  Sai em JSON.

.OUTPUTS
  0 = nenhum CERTEZA (pode haver REVISAR); 1 = ha CERTEZA; 2 = nao conseguiu ler os processos.
#>
[CmdletBinding()]
param(
  [ValidateRange(0, 10080)][int]$MinutosMinimos = 10,
  [ValidateRange(0, 100000)][int]$MinutosRevisar = 120,
  [switch]$Json
)

$ErrorActionPreference = 'Stop'

$nomesAlvo = @(
  'tail.exe', 'grep.exe', 'sed.exe', 'awk.exe', 'gawk.exe', 'cat.exe', 'sleep.exe', 'timeout.exe',
  'bash.exe', 'sh.exe', 'node.exe', 'esbuild.exe', 'java.exe', 'python.exe', 'uv.exe', 'uvx.exe',
  'cmd.exe', 'chrome.exe', 'chrome-headless-shell.exe', 'msedge.exe'
)
$nomesVigia = @('tail.exe', 'grep.exe', 'sed.exe', 'awk.exe', 'gawk.exe', 'cat.exe')
# Processos que mantem os filhos "com dono" enquanto estao vivos.
$ancoras = @(
  'claude.exe', 'windowsterminal.exe', 'openconsole.exe', 'conhost.exe', 'explorer.exe',
  'services.exe', 'svchost.exe', 'wininit.exe', 'winlogon.exe', 'nssm.exe', 'code.exe',
  'idea64.exe', 'taskhostw.exe', 'sihost.exe'
)
$marcasNavegadorDeTeste = @('ms-playwright', '--remote-debugging-port', '--headless', 'chrome-headless-shell')
$padraoServidorDev = '(ng(\.js)?"?\s+serve|[\\/]vite(\.js)?["\s]|webpack(-dev-server)?\b.*serve|esbuild(\.exe)?"?\s+--service|npm-cli\.js"?\s+(start|run\s+dev))'

try {
  $todos = @(Get-CimInstance Win32_Process -OperationTimeoutSec 30)
} catch {
  Write-Error "Nao consegui ler os processos: $($_.Exception.Message)"
  exit 2
}

$porPid = @{}
$filhos = @{}
foreach ($p in $todos) {
  $porPid[[int]$p.ProcessId] = $p
  $pp = [int]$p.ParentProcessId
  if (-not $filhos.ContainsKey($pp)) { $filhos[$pp] = New-Object System.Collections.Generic.List[int] }
  $filhos[$pp].Add([int]$p.ProcessId)
}

# PIDs de apps locais subidos de proposito (opcional; ver .DESCRIPTION).
$pidsAppsLocais = @{}
$pastaApps = Join-Path $env:LOCALAPPDATA 'apps-locais'
if (Test-Path -LiteralPath $pastaApps) {
  foreach ($f in Get-ChildItem -LiteralPath $pastaApps -Filter '*.json' -File -ErrorAction SilentlyContinue) {
    if ($f.Length -gt 1MB) { continue }
    try {
      $texto = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8
      foreach ($m in [regex]::Matches($texto, '"(?:pid|pids|Pid|Pids)"\s*:\s*\[?\s*([0-9,\s]+)')) {
        foreach ($n in ($m.Groups[1].Value -split '[,\s]+')) { if ($n -match '^\d{1,7}$') { $pidsAppsLocais[[int]$n] = $true } }
      }
    } catch { Write-Verbose "ignorado $($f.Name): $($_.Exception.Message)" }
  }
}

$escutando = @{}
try {
  foreach ($c in Get-NetTCPConnection -State Listen -ErrorAction Stop) { $escutando[[int]$c.OwningProcess] = $true }
} catch { Write-Verbose "sem lista de portas: $($_.Exception.Message)" }

# Programas do Git Bash (MSYS): no Windows o "pai" de um estagio de pipe e um processo de fork que
# morre logo; o pai de verdade so aparece no `ps -W` do proprio Git Bash (PID MSYS -> WINPID).
$msysPorWin = @{}; $msysVivos = @{}; $winPorMsys = @{}
$psMsys = 'C:\Program Files\Git\usr\bin\ps.exe'
if (Test-Path -LiteralPath $psMsys) {
  try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $psMsys; $psi.Arguments = '-W'
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $leitura = $proc.StandardOutput.ReadToEndAsync()
    if (-not $proc.WaitForExit(15000)) { $proc.Kill(); throw 'ps -W passou de 15 s' }
    foreach ($linha in ($leitura.Result -split "`r?`n")) {
      if ($linha -match '^\s*(\d+)\s+(\d+)\s+\d+\s+(\d+)\s') {
        $mp = [int]$matches[1]; $mpp = [int]$matches[2]; $wp = [int]$matches[3]
        $msysVivos[$mp] = $true
        if ($mpp -gt 0) { $msysPorWin[$wp] = @{ Pid = $mp; Ppid = $mpp }; $winPorMsys[$mp] = $wp }
      }
    }
  } catch { Write-Verbose "sem ps -W: $($_.Exception.Message)" }
}
$temMsys = $msysPorWin.Count -gt 0

# Pai efetivo: pelo MSYS quando o processo tem pai MSYS (PPID > 1), senao pelo Windows.
function Get-PaiMsys($proc) {
  $info = $msysPorWin[[int]$proc.ProcessId]
  if (-not $info -or $info.Ppid -le 1) { return $null }
  return $info
}

function Test-PaiVivo($filho) {
  $m = Get-PaiMsys $filho
  if ($m) { return $msysVivos.ContainsKey($m.Ppid) }
  $pai = $porPid[[int]$filho.ParentProcessId]
  if (-not $pai) { return $false }
  if ($pai.CreationDate -and $filho.CreationDate -and $pai.CreationDate -gt $filho.CreationDate) { return $false }
  return $true
}

function Get-Situacao($proc) {
  $atual = $proc; $vistos = @{}
  for ($i = 0; $i -lt 64; $i++) {
    $id = [int]$atual.ProcessId
    if ($vistos.ContainsKey($id)) { break }
    $vistos[$id] = $true
    if ($pidsAppsLocais.ContainsKey($id)) { return @{ Solto = $false } }
    if ($i -gt 0 -and $ancoras -contains $atual.Name.ToLowerInvariant()) { return @{ Solto = $false } }
    if ([int]$atual.ParentProcessId -le 4) { return @{ Solto = $false } }
    if (-not (Test-PaiVivo $atual)) { return @{ Solto = $true; Raiz = $id } }
    $m = Get-PaiMsys $atual
    $proximo = if ($m) { $porPid[[int]$winPorMsys[$m.Ppid]] } else { $porPid[[int]$atual.ParentProcessId] }
    if (-not $proximo) { return @{ Solto = $false } }   # pai MSYS vivo sem processo Windows visivel: na duvida, tem dono
    $atual = $proximo
  }
  return @{ Solto = $false }
}

function Test-ArvoreEscuta([int]$raiz) {
  $fila = New-Object System.Collections.Generic.Queue[int]; $fila.Enqueue($raiz); $n = 0
  while ($fila.Count -gt 0 -and $n -lt 500) {
    $id = $fila.Dequeue(); $n++
    if ($escutando.ContainsKey($id)) { return $true }
    if ($filhos.ContainsKey($id)) { foreach ($f in $filhos[$id]) { $fila.Enqueue($f) } }
  }
  return $false
}

$agora = Get-Date
$achados = foreach ($p in $todos) {
  $nome = $p.Name.ToLowerInvariant()
  if ($nomesAlvo -notcontains $nome) { continue }
  $cl = [string]$p.CommandLine
  if ($nome -match '^(chrome|msedge)') {
    $deTeste = $false
    foreach ($m in $marcasNavegadorDeTeste) { if ($cl -like "*$m*") { $deTeste = $true; break } }
    if (-not $deTeste) { continue }
  }
  # Host de mensagens de extensao do navegador (o navegador pessoal o lanca e o mantem).
  if ($cl -match 'chrome-extension://|NativeHost|extension-host') { continue }
  if (-not $p.CreationDate) { continue }
  $idadeMin = ($agora - $p.CreationDate).TotalMinutes
  if ($idadeMin -lt $MinutosMinimos) { continue }
  $s = Get-Situacao $p
  if (-not $s.Solto) { continue }

  $classe = 'REVISAR'
  $motivo = 'solto ha {0:N0} min' -f $idadeMin
  if ($nomesVigia -contains $nome -and -not (Test-PaiVivo $p)) {
    # Sem o `ps -W` o pai do Windows engana nos estagios de pipe: rebaixa para REVISAR.
    if ($temMsys) { $classe = 'CERTEZA'; $motivo = 'vigia de log com o pai morto' }
    elseif ($idadeMin -lt $MinutosRevisar) { continue }
    else { $motivo = 'vigia de log com o pai morto (sem ps -W para confirmar)' }
  } elseif ($cl -match $padraoServidorDev -and -not (Test-ArvoreEscuta ([int]$p.ProcessId)) -and -not (Test-ArvoreEscuta ([int]$s.Raiz))) {
    # a porta costuma ser do node que lancou o esbuild, nao do esbuild: olha a arvore toda a partir da raiz solta (licoes R23)
    $classe = 'CERTEZA'; $motivo = 'servidor de dev solto sem porta escutando'
  } elseif ($idadeMin -lt $MinutosRevisar) {
    continue
  }

  $priv = 0
  try { $priv = [math]::Round((Get-Process -Id $p.ProcessId -ErrorAction Stop).PrivateMemorySize64 / 1MB) } catch { continue }
  if ($cl.Length -gt 140) { $cl = $cl.Substring(0, 140) + '...' }
  [pscustomobject]@{
    Classe   = $classe
    PID      = [int]$p.ProcessId
    Nome     = $p.Name
    Desde    = $p.CreationDate.ToString('yyyy-MM-dd HH:mm')
    MB       = $priv
    RaizSolta = $s.Raiz
    Motivo   = $motivo
    Comando  = $cl
  }
}
$achados = @($achados | Sort-Object Classe, Desde)
$certeza = @($achados | Where-Object Classe -eq 'CERTEZA')

if ($Json) {
  ConvertTo-Json -InputObject $achados -Depth 3
} elseif ($achados.Count -eq 0) {
  'Nenhum processo orfao de desenvolvimento/teste.'
} else {
  $total = ($achados | Measure-Object MB -Sum).Sum
  "Soltos: $($achados.Count) processos ($($certeza.Count) CERTEZA), $total MB privados."
  'Encerrar pela raiz: taskkill /PID <RaizSolta> /T /F. REVISAR pode ser trabalho longo de outra sessao: conferir antes.'
  $achados | Format-Table -AutoSize -Wrap | Out-String -Width 250
}
if ($certeza.Count -gt 0) { exit 1 } else { exit 0 }
