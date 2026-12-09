<#
.SYNOPSIS
  Lista contas reais do Windows ou mede o uso de um pacote Appx em cada conta.

.DESCRIPTION
  Sem -Pacote, lista SID, nome e pasta de perfil das contas reais (ignora .bak e contas de servico).
  Com -Pacote, mede AppData\Local\Packages\<PFN> em cada conta (fora de \AC\ e \SystemAppData\,
  teto de 200 mil entradas): 4 arquivos ou menos = "nunca aberto".

.EXAMPLE
  contas.ps1
  contas.ps1 -Pacote Microsoft.BingWeather_8wekyb3d8bbwe
  contas.ps1 -Pacote BingWeather

.OUTPUTS
  0 = ok; 1 = pacote nao encontrado.
#>
[CmdletBinding()]
param(
  [string]$Pacote
)
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

$contas = @(Get-ContasReais)
if (-not $Pacote) {
  foreach ($c in $contas) {
    "$($c.Nome)`t$($c.SID)`t$($c.Pasta)"
  }
  exit 0
}

$pfn = $Pacote
if ($Pacote -notmatch '^[^\\/:*?"<>|]+_[a-z0-9]{13}$') {
  $pkg = $null
  if (Test-Admin) {
    $pkg = Get-AppxPackage -AllUsers -Name "*$Pacote*" -ErrorAction SilentlyContinue | Select-Object -First 1
  } else {
    $pkg = Get-AppxPackage -Name "*$Pacote*" -ErrorAction SilentlyContinue | Select-Object -First 1
  }
  if ($pkg) { $pfn = $pkg.PackageFamilyName }
}

foreach ($c in $contas) {
  $pastaPkg = Join-Path $c.Pasta "AppData\Local\Packages\$pfn"
  $m = Measure-PacoteNaPasta -PastaPacote $pastaPkg
  $data = if ($m.MaisNovo) { $m.MaisNovo.ToString('yyyy-MM-dd HH:mm') } else { '-' }
  $extra = if ($m.Truncado) { ' (truncado em 200k)' } else { '' }
  switch ($m.Estado) {
    'sem acesso'   { "$($c.Nome)`tsem acesso`t$pastaPkg" }
    'ausente'      { "$($c.Nome)`tausente`t$pastaPkg" }
    'nunca aberto' { "$($c.Nome)`tnunca aberto ($($m.Arquivos) arq, $data)$extra" }
    default        { "$($c.Nome)`tusado ($($m.Arquivos) arq, $data)$extra" }
  }
}
exit 0
