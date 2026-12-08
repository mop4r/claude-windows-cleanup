<#
.SYNOPSIS
  Cria um ponto de restauracao do Windows antes de um lote de ajustes (servico, registro, politica).

.DESCRIPTION
  Passa por cima do limite de 1 ponto por 24 h (zera SystemRestorePointCreationFrequency so
  durante a criacao e devolve o valor de antes) e confere que o ponto novo apareceu.
  Precisa de administrador.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File restauracao.ps1 -Descricao "antes da telemetria"

.OUTPUTS
  0 = criado (imprime o numero); 1 = falhou; 2 = sem administrador; 3 = protecao do sistema desligada.
#>
[CmdletBinding()]
param(
  [ValidateLength(1, 200)][string]$Descricao = 'limpeza-windows: antes de ajustes',
  # Liga a protecao do disco do sistema se estiver desligada.
  [switch]$LigarProtecao
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

if (-not (Test-Admin)) { Write-Output 'FALHOU  precisa de PowerShell como administrador'; exit 2 }
try {
  $n = New-PontoRestauracao -Descricao $Descricao -LigarProtecao:$LigarProtecao
  Write-Output "ok      ponto de restauracao $n criado ($Descricao)"
  exit 0
} catch {
  Write-Output "FALHOU  $($_.Exception.Message)"
  if ($_.Exception.GetType().Name -eq 'ProtecaoDesligadaException') { exit 3 }
  exit 1
}
