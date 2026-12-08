# Checagem periodica de drivers (placa-mae ASUS e/ou GPU AMD), configurada por drivers.json na raiz da skill.
# Sem drivers.json, ou com a placa diferente da configurada, sai calado (pode rodar em todo SessionStart).
# Quando ha versao nova, imprime o JSON de additionalContext para o Claude aplicar references/drivers.md.
# Uso manual: powershell -NoProfile -ExecutionPolicy Bypass -File checar_drivers.ps1 -Forcar -Texto [-Config <arq>]
param([switch]$Forcar, [switch]$Texto, [string]$Config)
$ErrorActionPreference = 'Stop'

function Sair([string]$motivo) { if ($Texto -and $motivo) { $motivo }; exit 0 }

# ---------------------------------------------------------------- configuracao
if (-not $Config) { $Config = Join-Path (Split-Path $PSScriptRoot -Parent) 'drivers.json' }
if (-not (Test-Path -LiteralPath $Config -PathType Leaf)) { Sair "sem configuracao: copie drivers.exemplo.json para $Config e ajuste" }
if ((Get-Item -LiteralPath $Config).Length -gt 64KB) { Sair 'drivers.json maior que 64 KB: recusado' }
try { $cfg = [IO.File]::ReadAllText($Config) | ConvertFrom-Json } catch { Sair "drivers.json invalido: $($_.Exception.Message)" }
if (-not $cfg) { Sair 'drivers.json vazio' }

function Texto-Curto($v, [int]$max) { $s = "$v"; if (-not $s -or $s.Length -gt $max) { return $null }; return $s }
function Url-Permitida($v, [string]$dominios) {
  $s = Texto-Curto $v 400
  if ($s -and $s -match "^https://($dominios)/[A-Za-z0-9._~%/?&=:+,;-]*$") { return $s }
  return $null
}

$placaCfg = Texto-Curto $cfg.placa 100
if (-not $placaCfg) { Sair 'drivers.json: "placa" falta ou passa de 100 caracteres' }
$dias = 30
if ($null -ne $cfg.diasEntreChecagens) {
  $dias = [int]$cfg.diasEntreChecagens
  if ($dias -lt 1 -or $dias -gt 365) { Sair 'drivers.json: "diasEntreChecagens" fora de 1..365' }
}
$asusCfg = $cfg.asus; $amdCfg = $cfg.amd
if ($asusCfg) {
  $asusApi = Url-Permitida $asusCfg.apiUrl 'www\.asus\.com'
  if (-not $asusApi) { Sair 'drivers.json: "asus.apiUrl" precisa ser https://www.asus.com/...' }
  $asusItens = @($asusCfg.itens)
  if ($asusItens.Count -gt 30) { Sair 'drivers.json: "asus.itens" com mais de 30 itens' }
  foreach ($it in $asusItens) {
    if (-not (Texto-Curto $it.nome 80) -or -not (Texto-Curto $it.dispositivo 200) -or -not (Texto-Curto $it.grupo 60) -or -not (Texto-Curto $it.titulo 200)) {
      Sair 'drivers.json: cada item de "asus.itens" precisa de nome, dispositivo, grupo e titulo (curtos)'
    }
  }
}
if ($amdCfg) {
  $amdPagina = Url-Permitida $amdCfg.pagina 'www\.amd\.com'
  $amdPadrao = Texto-Curto $amdCfg.padraoArquivo 200
  if (-not $amdPagina -or -not $amdPadrao) { Sair 'drivers.json: "amd.pagina" (https://www.amd.com/...) e "amd.padraoArquivo" sao obrigatorios' }
}
$lembretes = @($cfg.lembretes | Where-Object { $_ } | Select-Object -First 5 | ForEach-Object { Texto-Curto $_ 300 } | Where-Object { $_ })

# ---------------------------------------------------------------- este PC e o configurado?
$placa = (Get-CimInstance Win32_BaseBoard -OperationTimeoutSec 30).Product
if ($placa -ne $placaCfg) { Sair "placa deste PC ($placa) diferente da configurada ($placaCfg)" }

$estadoDir = Join-Path $env:LOCALAPPDATA 'claude-drivers'
$carimbo = Join-Path $estadoDir 'ultima-checagem.txt'
if (-not $Forcar -and (Test-Path -LiteralPath $carimbo)) {
  try { $ultima = [datetime]::ParseExact((Get-Content -LiteralPath $carimbo -TotalCount 1), 'yyyy-MM-dd', $null) } catch { $ultima = [datetime]::MinValue }
  if (((Get-Date) - $ultima).TotalDays -lt $dias) { Sair "ultima checagem ha menos de $dias dias" }
}

# ---------------------------------------------------------------- consultas
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/150 Safari/537.36'
$curl = Join-Path $env:SystemRoot 'System32\curl.exe'
function Baixar-Texto([string]$url) {
  $saida = & $curl -sSL -m 40 --max-filesize 8388608 --proto '=https' -A $ua $url 2>$null
  if ($LASTEXITCODE -ne 0) { return $null }
  return ($saida -join "`n")
}
function Versao($s) { $m = [regex]::Match("$s", '\d+(\.\d+){1,3}'); if ($m.Success) { try { [version]$m.Value } catch { $null } } else { $null } }
# Texto vindo de fora (site do fabricante) entra no contexto do Claude: so passa o formato esperado.
function Versao-Limpa($s) { $m = [regex]::Match("$s", '^\s*v?(\d+(\.\d+){1,3})\s*$'); if ($m.Success) { $m.Groups[1].Value } else { $null } }
function Data-Limpa($s) { if ("$s" -match '^[0-9/.-]{4,12}$') { "$s" } else { '' } }

$drv = @(Get-CimInstance Win32_PnPSignedDriver -OperationTimeoutSec 60)
function Instalada([string]$padrao) { ($drv | Where-Object { $_.DeviceName -match $padrao } | Select-Object -First 1).DriverVersion }

$itens = New-Object System.Collections.Generic.List[object]
$falhas = New-Object System.Collections.Generic.List[string]

if ($asusCfg) {
  $asus = $null
  $txt = Baixar-Texto $asusApi
  if ($txt) { try { $asus = $txt | ConvertFrom-Json } catch { $asus = $null } }
  if (-not $asus -or $asus.Status -ne 'SUCCESS') { $falhas.Add('API da ASUS nao respondeu') }
  else {
    $arquivos = foreach ($g in @($asus.Result.Obj)) {
      foreach ($f in @($g.Files)) {
        [pscustomobject]@{ Grupo = "$($g.Name)"; Titulo = "$($f.Title)"; Versao = "$($f.Version)"; Data = "$($f.ReleaseDate)"
          Url = ("$($f.DownloadUrl.Global)" -replace '\?model=.*$', '') }
      }
    }
    foreach ($it in $asusItens) {
      $novo = $arquivos | Where-Object { $_.Grupo -eq $it.grupo -and $_.Titulo -match $it.titulo } |
        Sort-Object { try { [datetime]$_.Data } catch { [datetime]::MinValue } } -Descending | Select-Object -First 1
      $inst = if ($it.instalada) { "$($it.instalada)" } else { Instalada $it.dispositivo }
      # Pacotes que nao aparecem nos dispositivos (ex.: Chipset INF): a versao esta no titulo
      $vNova = $null
      if ($novo) {
        $vNova = $novo.Versao
        if ($it.versaoNoTitulo) { $m = [regex]::Match($novo.Titulo, 'version ([\d.]+)'); if ($m.Success) { $vNova = $m.Groups[1].Value } }
      }
      if ($novo) { $itens.Add(@{ Nome = $it.nome; Inst = $inst; Versao = $vNova; Data = $novo.Data; Url = $novo.Url }) }
    }
  }
}

if ($amdCfg) {
  $pag = Baixar-Texto $amdPagina
  if (-not $pag) { $falhas.Add('pagina da AMD nao respondeu') }
  else {
    try { $re = [regex]::new($amdPadrao, 'IgnoreCase', [timespan]::FromSeconds(2)) } catch { Sair "drivers.json: amd.padraoArquivo nao e uma regex valida" }
    try {
      $achado = $re.Matches($pag) | Where-Object { $_.Groups.Count -gt 1 -and (Versao $_.Groups[1].Value) } |
        Sort-Object { Versao $_.Groups[1].Value } -Descending | Select-Object -First 1
    } catch [System.Text.RegularExpressions.RegexMatchTimeoutException] { $achado = $null }
    $classe = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    $radeon = Get-ChildItem -LiteralPath $classe -ErrorAction SilentlyContinue | ForEach-Object { (Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).RadeonSoftwareVersion } | Where-Object { $_ } | Select-Object -First 1
    if ($achado -and $achado.Value -match '^[A-Za-z0-9._-]{1,200}$') {
      $itens.Add(@{ Nome = 'Video AMD (Adrenalin)'; Inst = $radeon; Versao = $achado.Groups[1].Value; Data = ''; Url = "https://drivers.amd.com/drivers/$($achado.Value)" })
    } else { $falhas.Add('nenhum arquivo da AMD casou com amd.padraoArquivo') }
  }
}

$novos = foreach ($i in $itens) {
  $vn = Versao-Limpa $i.Versao
  if (-not $vn) { continue }
  $vi = Versao $i.Inst
  if (-not $vi -or (Versao $vn) -gt $vi) {
    $url = Url-Permitida $i.Url '[A-Za-z0-9.-]*\.(asus|amd)\.com'
    $instTxt = if ($vi) { "$vi" } else { 'nao encontrado' }
    "- $($i.Nome): instalado $instTxt -> novo $vn $(Data-Limpa $i.Data) $(if ($url) { $url } else { '(link fora do dominio do fabricante: omitido)' })"
  }
}

# So grava o carimbo quando todas as fontes responderam; senao tenta de novo na proxima sessao.
if (-not $falhas.Count) {
  New-Item -ItemType Directory -Force -Path $estadoDir | Out-Null
  (Get-Date).ToString('yyyy-MM-dd') | Set-Content -LiteralPath $carimbo -Encoding ASCII
}
$bios = (Get-CimInstance Win32_BIOS -OperationTimeoutSec 30).SMBIOSBIOSVersion
$lista = if ($novos) { $novos -join "`n" } else { '- nenhum driver novo' }
$msg = "[checagem periodica de drivers] Resultado:`n$lista`n- BIOS instalada: $bios (conferir a mao no site do fabricante; BIOS nunca se atualiza sozinho)"
if ($asusCfg -and $asusCfg.paginaBios) { $pb = Url-Permitida $asusCfg.paginaBios 'www\.asus\.com'; if ($pb) { $msg += " $pb" } }
foreach ($l in $lembretes) { $msg += "`n- $l" }
foreach ($f in $falhas) { $msg += "`n- AVISO: $f (tenta de novo na proxima sessao)" }
if ($novos) { $msg += "`nInstrucao: carregar a skill limpeza-windows e seguir references/drivers.md para baixar, conferir e instalar estes drivers, avisando o usuario em uma linha no inicio da resposta (antes de instalar o de video ou o de rede, que piscam a tela ou derrubam a conexao por segundos)." }
else { $msg += "`nInstrucao: so contar ao usuario em uma linha que a checagem de drivers rodou e o que ela achou." }
if ($Texto) { $msg; exit 0 }
@{ hookSpecificOutput = @{ hookEventName = 'SessionStart'; additionalContext = $msg } } | ConvertTo-Json -Depth 4 -Compress
