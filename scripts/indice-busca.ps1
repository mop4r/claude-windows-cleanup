<#
.SYNOPSIS
  Lista, exclui ou inclui pastas no escopo do Windows Search pela API COM, com desfazer.

.DESCRIPTION
  Executa autoconferencia da interop COM antes de qualquer operacao.
  -Listar funciona sem administrador; -Excluir e -Incluir exigem administrador.

.EXAMPLE
  indice-busca.ps1 -Listar
  indice-busca.ps1 -Excluir "C:\Dados\Build,C:\Dados\Temp" -Simular
  indice-busca.ps1 -Incluir C:\Dados\Projetos

.OUTPUTS
  0 = ok; 1 = algum item FALHOU ou interop nao confere; 2 = sem administrador; 3 = ponto de restauracao nao criado.
#>
[CmdletBinding()]
param(
  [switch]$Listar,
  [string[]]$Excluir,
  [string[]]$Incluir,
  [switch]$Simular,
  [switch]$SemPontoRestauracao
)
$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

function Resolve-PastasBusca([string[]]$Lista) {
  $saida = New-Object System.Collections.Generic.List[string]
  foreach ($item in @($Lista)) {
    if (-not $item) { continue }
    foreach ($parte in ($item -split ',')) {
      $p = $parte.Trim()
      if ($p) { $saida.Add($p) }
    }
  }
  return @($saida.ToArray())
}

function ConvertTo-UrlBusca([Parameter(Mandatory)][string]$Pasta) {
  if ($Pasta -match '(^|[\\/])\.\.([\\/]|$)') {
    throw "caminho nao pode conter '..': $Pasta"
  }
  if (-not [IO.Path]::IsPathRooted($Pasta) -or $Pasta -notmatch '^[A-Za-z]:\\') {
    throw "caminho precisa ser absoluto local (ex: C:\Pasta): $Pasta"
  }
  $full = [IO.Path]::GetFullPath($Pasta)
  if (-not [IO.Directory]::Exists($full)) {
    throw "pasta nao existe: $full"
  }
  $attr = [IO.File]::GetAttributes($full)
  if (($attr -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw "pasta e reparse point/juncao (nao permitido): $full"
  }
  if (-not $full.EndsWith('\')) { $full += '\' }
  return ('file:///' + $full)
}

$urlsExcluir = New-Object System.Collections.Generic.List[string]
$urlsIncluir = New-Object System.Collections.Generic.List[string]
try {
  foreach ($p in (Resolve-PastasBusca $Excluir)) { $urlsExcluir.Add((ConvertTo-UrlBusca $p)) }
  foreach ($p in (Resolve-PastasBusca $Incluir)) { $urlsIncluir.Add((ConvertTo-UrlBusca $p)) }
} catch {
  "FALHOU  $($_.Exception.Message)"
  exit 1
}

if (-not (Test-InteropBusca)) {
  'FALHOU  interop do indice nao confere; nada foi mudado'
  exit 1
}

if ($Listar) {
  $regras = @(Get-RegrasUsuarioBusca)
  if (-not $regras) {
    'nao ha  regras de usuario no indice'
    exit 0
  }
  foreach ($r in $regras) {
    $tipo = if ($r.Incluir) { 'incluir' } else { 'excluir' }
    $est = if ($r.NoEscopo) { 'no escopo' } else { 'fora do escopo' }
    "$tipo`t$est`t$($r.Url)"
  }
  exit 0
}

if ($urlsExcluir.Count -eq 0 -and $urlsIncluir.Count -eq 0) {
  'Informe -Listar, -Excluir <pasta[,pasta]> ou -Incluir <pasta[,pasta]>.'
  exit 0
}

$lote = $null
if (-not $Simular) {
  if (-not (Test-Admin)) { 'FALHOU  precisa de PowerShell como administrador'; exit 2 }
  $ponto = $null
  if (-not $SemPontoRestauracao) {
    try { $ponto = New-PontoRestauracao -Descricao 'limpeza-windows: antes do indice de busca'; "ok      ponto de restauracao $ponto" }
    catch { "FALHOU  ponto de restauracao: $($_.Exception.Message) (nada foi mudado; -SemPontoRestauracao para seguir sem)"; exit 3 }
  }
  $lote = New-LoteAjuste -Descricao 'indice-busca: alterar escopo' -PontoRestauracao $ponto
}

$saidas = New-Object System.Collections.Generic.List[string]
foreach ($u in $urlsExcluir) {
  if ($Simular) {
    $inc = Get-EscopoBuscaIncluido -Url $u
    $linha = if (-not $inc) { "ja      escopo $u (excluido)" } else { "mudaria escopo $u`: incluido -> excluido" }
  } else {
    $linha = Set-EscopoBuscaAjuste -Lote $lote -Url $u -Incluir $false
  }
  $saidas.Add($linha)
  $linha
}
foreach ($u in $urlsIncluir) {
  if ($Simular) {
    $inc = Get-EscopoBuscaIncluido -Url $u
    $linha = if ($inc) { "ja      escopo $u (incluido)" } else { "mudaria escopo $u`: excluido -> incluido" }
  } else {
    $linha = Set-EscopoBuscaAjuste -Lote $lote -Url $u -Incluir $true
  }
  $saidas.Add($linha)
  $linha
}

if ($Simular) { 'fim: simulacao (nada foi mudado)'; exit 0 }
$falhas = @($saidas | Where-Object { $_ -match '^FALHOU' }).Count
"fim: lote $lote, $falhas falha(s)  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhas) { exit 1 }
exit 0
