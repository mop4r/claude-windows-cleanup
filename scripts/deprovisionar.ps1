<#
.SYNOPSIS
  Marca pacotes AppX/MSIX como deprovisionados para que o Windows Update nao os reinstale.

.DESCRIPTION
  Depois que um app foi removido de todas as contas e da imagem, cria a chave
  HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\<familia>
  usando New-ChaveAjuste (desfazer com scripts\desfazer.ps1 -Lote <lote>).

.EXAMPLE
  deprovisionar.ps1 -Familia Microsoft.BingWeather_8wekyb3d8bbwe -Simular
  deprovisionar.ps1 -Familia Microsoft.BingWeather_8wekyb3d8bbwe

.OUTPUTS
  0 = ok; 1 = algum item FALHOU; 2 = sem administrador; 3 = ponto de restauracao nao criado.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidateCount(1, 50)][string[]]$Familia,
  [switch]$Simular,
  [switch]$MesmoInstalado,
  [switch]$SemPontoRestauracao
)
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

foreach ($f in $Familia) {
  if (-not (Test-FamiliaPacote $f)) {
    "FALHOU  familia de pacote invalida: $f"
    exit 1
  }
}

$instalados = @()
if (-not $MesmoInstalado) {
  # Falha fechada: sem a lista de todas as contas (sem admin, servico AppX parado) nao da para
  # saber se o app ainda esta instalado, e deprovisionar um app instalado o deixa orfao.
  try { $instalados = @(Get-AppxPackage -AllUsers -ErrorAction Stop | Select-Object -ExpandProperty PackageFamilyName) }
  catch {
    "FALHOU  nao consegui listar os apps de todas as contas ($($_.Exception.Message)); rode como administrador"
    exit $(if (Test-Admin) { 1 } else { 2 })
  }
}

$baseChave = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned'

if ($Simular) {
  $recusadas = 0
  foreach ($f in $Familia) {
    if (-not $MesmoInstalado -and ($instalados -contains $f)) {
      "FALHOU  $f ainda esta instalado em alguma conta (use -MesmoInstalado para forcar)"
      $recusadas++
      continue
    }
    $chave = "$baseChave\$f"
    if (Test-Path -LiteralPath $chave) { "ja      $chave" }
    else { "mudaria $chave`: <sem chave> -> <chave>" }
  }
  'fim: simulacao (nada foi mudado)'
  if ($recusadas) { exit 1 }
  exit 0
}

if (-not (Test-Admin)) { 'FALHOU  precisa de PowerShell como administrador'; exit 2 }
$ponto = $null
if (-not $SemPontoRestauracao) {
  try { $ponto = New-PontoRestauracao -Descricao 'limpeza-windows: antes de deprovisionar'; "ok      ponto de restauracao $ponto" }
  catch { "FALHOU  ponto de restauracao: $($_.Exception.Message) (nada foi mudado; -SemPontoRestauracao para seguir sem)"; exit 3 }
}

$lote = New-LoteAjuste -Descricao ('deprovisionar: ' + ($Familia -join ', ')) -PontoRestauracao $ponto
$saidas = New-Object System.Collections.Generic.List[string]
foreach ($f in $Familia) {
  if (-not $MesmoInstalado -and ($instalados -contains $f)) {
    $msg = "FALHOU  $f ainda esta instalado em alguma conta (use -MesmoInstalado para forcar)"
    $saidas.Add($msg); $msg
    continue
  }
  $r = New-ChaveAjuste -Lote $lote -Chave "$baseChave\$f"
  $saidas.Add($r); $r
}

$falhas = @($saidas | Where-Object { $_ -match '^FALHOU' }).Count
"fim: lote $lote, $falhas falha(s)  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhas) { exit 1 }
exit 0
