<#
.SYNOPSIS
  Lista e desfaz ajustes feitos pela skill (registro de ajustes em estado\<PC>\ajustes.jsonl).

.EXAMPLE
  desfazer.ps1                      # lista os lotes deste PC
  desfazer.ps1 -Detalhar <lote>     # itens de um lote
  desfazer.ps1 -Lote <lote>         # desfaz o lote inteiro (do ultimo item para o primeiro)
  desfazer.ps1 -Id "<lote>#3"       # desfaz um item
  desfazer.ps1 -Ultimo              # desfaz o lote mais recente

.NOTES
  Item cujo valor mudou depois do ajuste (outro programa, o usuario) nao volta: sai como MUDOU.
  -Forcar volta mesmo assim. HKLM, servico e tarefa precisam de administrador.
#>
[CmdletBinding(DefaultParameterSetName = 'Listar')]
param(
  [Parameter(ParameterSetName = 'Detalhar', Mandatory)][string]$Detalhar,
  [Parameter(ParameterSetName = 'Lote', Mandatory)][string]$Lote,
  [Parameter(ParameterSetName = 'Id', Mandatory)][string]$Id,
  [Parameter(ParameterSetName = 'Ultimo', Mandatory)][switch]$Ultimo,
  [Parameter(ParameterSetName = 'Lote')][Parameter(ParameterSetName = 'Id')][Parameter(ParameterSetName = 'Ultimo')][switch]$Forcar
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib\Ajustes.psm1') -Force

switch ($PSCmdlet.ParameterSetName) {
  'Listar' {
    Write-Output "arquivo: $(Get-ArquivoAjustes)"
    $l = @(Get-Ajustes)
    if (-not $l.Count) { Write-Output 'nenhum ajuste registrado neste PC'; break }
    $l | Format-Table Lote, Quando, Itens, Desfeitos, Falhas, Ponto, Descricao -AutoSize | Out-String -Width 220
  }
  'Detalhar' { Get-Ajustes -Lote $Detalhar | Format-Table -AutoSize | Out-String -Width 220 }
  'Lote' { Undo-Ajuste -Lote $Lote -Forcar:$Forcar }
  'Id' { Undo-Ajuste -Id $Id -Forcar:$Forcar }
  'Ultimo' { Undo-Ajuste -Ultimo -Forcar:$Forcar }
}
