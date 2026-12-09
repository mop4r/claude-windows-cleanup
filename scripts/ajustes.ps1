<#
.SYNOPSIS
  Ajustes opcionais de comportamento, Explorer, Update, energia e usabilidade do Windows (idempotente).

.DESCRIPTION
  So aplica o que o usuario escolher em -Extras (sem base automatica).
  Extras disponiveis:
    ExtensoesOcultos     mostra extensoes de arquivos e pastas ocultas no Explorer
    AutoPlay             desliga AutoPlay de midia removivel
    ReabrirSessao        apos reiniciar pelo Update, o Windows nao entra sozinho na conta (pede a senha)
    AssistenciaRemota    desliga Assistencia Remota do Windows
    WebDesconhecida      impede buscar na web programa para abrir arquivo desconhecido
    AnonimoRede          impede enumeracao anonima de contas e compartilhamentos
    TelaAzulLegivel      mostra parametros tecnicos na tela azul (nao muda dump nem AutoReboot)
    UpdateSemReiniciar   impede reinicio automatico com usuario logado
    UpdateAvisar         Windows Update avisa antes de baixar e instalar
    DriverSoFabricante   impede Windows Update de sobrescrever drivers do fabricante
    SemInsider           bloqueia builds de previa (Windows Insider)
    DevHomeOutlook       remove tarefas OOBE de instalacao do Dev Home e novo Outlook
    AtrasoInicializacao  zera o atraso de inicializacao de apps do usuario no logon
    IndexacaoEnergia     respeita modo de energia na indexacao (se o indice existir)
    ManutencaoSemAcordar impede manutencao automatica de acordar o PC
    InicializacaoRapida  desliga Fast Startup (HiberbootEnabled=0; desligar passa a ser completo)
    MouseSemAceleracao  desliga aceleracao de ponteiro do mouse (curva linear)
    FecharAppTravado     reduz tempo de espera antes de encerrar app travado (2 s)
    ArquivamentoApps     impede arquivamento automatico de apps da Store
    SensorArmazenamento  ativa Storage Sense para temporarios/lixeira (nunca limpa Downloads nem OneDrive)

  Lotes com algum item HKLM exigem administrador. Lotes so HKCU rodam sem admin (com -SemPontoRestauracao implicito).
  Cada mudanca entra no registro de ajustes do PC (desfazer com scripts\desfazer.ps1 -Lote <lote>).

.EXAMPLE
  ajustes.ps1 -Listar
  ajustes.ps1 -Extras ExtensoesOcultos,MouseSemAceleracao -Simular
  ajustes.ps1 -Extras UpdateSemReiniciar,InicializacaoRapida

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
$catalogo = & (Join-Path $PSScriptRoot 'lib\CatalogoAjustes.ps1')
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
if (-not $Extras) {
  'Informe -Listar ou -Extras <nomes> (use Get-Help .\ajustes.ps1 para ver a lista).'
  exit 0
}

$precisaAdmin = $false
foreach ($nome in $Extras) {
  foreach ($it in $catalogo[$nome].Itens) {
    if ($it.K -like 'HKLM:\*') { $precisaAdmin = $true; break }
  }
  if ($precisaAdmin) { break }
}

$lote = $null
if (-not $Simular) {
  $ehAdmin = Test-Admin
  if ($precisaAdmin -and -not $ehAdmin) { 'FALHOU  este lote tem itens HKLM e precisa de PowerShell como administrador'; exit 2 }
  $ponto = $null
  if (-not $SemPontoRestauracao) {
    if (-not $ehAdmin) {
      'AVISO   sem administrador: ponto de restauracao pulado (-SemPontoRestauracao implicito; lote so HKCU)'
    } else {
      try { $ponto = New-PontoRestauracao -Descricao 'limpeza-windows: antes dos ajustes'; "ok      ponto de restauracao $ponto" }
      catch { "FALHOU  ponto de restauracao: $($_.Exception.Message) (nada foi mudado; -SemPontoRestauracao para seguir sem)"; exit 3 }
    }
  }
  $lote = New-LoteAjuste -Descricao ('ajustes: ' + ($Extras -join ', ')) -PontoRestauracao $ponto
}

$saidas = @(Invoke-Extras -Lote $lote -Catalogo $catalogo -Nomes $Extras -Simular:$Simular -PularPoliticasHklm:$pularPoliticas)
$saidas
if ($Simular) { 'fim: simulacao (nada foi mudado)'; exit 0 }
$falhas = @($saidas | Where-Object { $_ -match '^FALHOU' }).Count
"fim: lote $lote, $falhas falha(s)  (desfazer: scripts\desfazer.ps1 -Lote $lote)"
if ($falhas) { exit 1 }
exit 0
