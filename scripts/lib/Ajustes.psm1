<#
  Ajustes com desfazer duravel (registro, servico, tarefa agendada) e ponto de restauracao.

  Todo ajuste grava ANTES de mudar uma linha JSON em
  <skill>\estado\<PC>\ajustes.jsonl com o valor anterior, e o desfazer volta item a item.
  O arquivo e so acrescentado (nunca reescrito): "lote", "registro", "servico", "tarefa",
  "falhou" (o ajuste nao entrou) e "desfeito" (o item ja voltou).

  Arquivo ASCII de proposito: o Windows PowerShell 5.1 le .psm1 sem BOM como ANSI.
#>
Set-StrictMode -Version 2.0

$script:Arquivo = $null
$script:Contador = @{}
$script:TiposRegistro = @('String', 'ExpandString', 'DWord', 'QWord', 'Binary', 'MultiString')

# ---------------------------------------------------------------- arquivo de ajustes

function Get-ArquivoAjustes {
  if ($script:Arquivo) { return $script:Arquivo }
  $pc = $env:COMPUTERNAME
  if (-not $pc -or $pc -notmatch '^[A-Za-z0-9-]{1,63}$') { $pc = 'pc-sem-nome' }
  $raizSkill = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
  return (Join-Path $raizSkill "estado\$pc\ajustes.jsonl")
}

# So para teste: aponta o registro de ajustes para outro arquivo .jsonl.
function Set-ArquivoAjustes([Parameter(Mandatory)][string]$Caminho) {
  if ($Caminho -notmatch '\.jsonl$') { throw "arquivo de ajustes precisa terminar em .jsonl: $Caminho" }
  $script:Arquivo = [IO.Path]::GetFullPath($Caminho)
}

function Add-LinhaAjuste($Objeto) {
  $arq = Get-ArquivoAjustes
  $dir = Split-Path $arq -Parent
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $linha = ($Objeto | ConvertTo-Json -Compress -Depth 6) + "`n"
  $trava = New-Object Threading.Mutex($false, 'Global\limpeza-windows-ajustes')
  try {
    try { $pegou = $trava.WaitOne(30000) } catch [Threading.AbandonedMutexException] { $pegou = $true }
    if (-not $pegou) { throw 'registro de ajustes travado por outro processo ha 30 s' }
    try { [IO.File]::AppendAllText($arq, $linha, (New-Object Text.UTF8Encoding $false)) }
    finally { $trava.ReleaseMutex() }
  } finally { $trava.Dispose() }
}

function Read-LinhasAjuste {
  $arq = Get-ArquivoAjustes
  if (-not (Test-Path -LiteralPath $arq)) { return @() }
  $saida = New-Object System.Collections.Generic.List[object]
  $n = 0
  foreach ($linha in [IO.File]::ReadAllLines($arq, (New-Object Text.UTF8Encoding $false))) {
    $n++
    if (-not $linha.Trim()) { continue }
    if ($linha.Length -gt 100000) { Write-Warning "linha $n do registro de ajustes grande demais; ignorada"; continue }
    try { $saida.Add(($linha | ConvertFrom-Json)) }
    catch { Write-Warning "linha $n do registro de ajustes ilegivel; ignorada" }
  }
  return $saida.ToArray()
}

function Assert-Lote([string]$Lote) {
  if ($Lote -notmatch '^\d{8}-\d{6}-[0-9a-f]{4}$') { throw "lote invalido: $Lote" }
}

function New-IdItem([string]$Lote) {
  if (-not $script:Contador.ContainsKey($Lote)) { $script:Contador[$Lote] = 0 }
  $script:Contador[$Lote]++
  return ('{0}#{1}' -f $Lote, $script:Contador[$Lote])
}

function New-LoteAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][ValidateLength(1, 200)][string]$Descricao,
    [Nullable[long]]$PontoRestauracao
  )
  $lote = '{0:yyyyMMdd-HHmmss}-{1}' -f (Get-Date), ('{0:x4}' -f (Get-Random -Maximum 65536))
  Add-LinhaAjuste ([ordered]@{
      tipo = 'lote'; lote = $lote; quando = (Get-Date).ToString('o'); descricao = $Descricao
      pc = $env:COMPUTERNAME; usuario = $env:USERNAME; pontoRestauracao = $PontoRestauracao
    })
  return $lote
}

# ---------------------------------------------------------------- registro

function ConvertTo-CaminhoRegistro([string]$Chave) {
  if ($Chave -notmatch '^(HKLM|HKCU):\\(.+)$') { throw "chave fora do formato HKLM:\... ou HKCU:\...: $Chave" }
  $hive = if ($Matches[1] -eq 'HKLM') { [Microsoft.Win32.RegistryHive]::LocalMachine } else { [Microsoft.Win32.RegistryHive]::CurrentUser }
  $sub = $Matches[2].TrimEnd('\')
  if ($sub -match '\\\\' -or $sub -match '(^|\\)\.\.?(\\|$)') { throw "chave com trecho vazio ou ponto: $Chave" }
  return [pscustomobject]@{ Hive = $hive; Sub = $sub }
}

function Open-Base($Hive) { [Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive, [Microsoft.Win32.RegistryView]::Registry64) }

# Valor do registro -> forma guardada no JSON (sem perder nada).
function ConvertTo-ValorGuardado([string]$Tipo, $Valor) {
  switch ($Tipo) {
    'DWord' {
      $n = [int64]$Valor; if ($n -lt 0) { $n += 4294967296 }
      if ($n -lt 0 -or $n -gt 4294967295) { throw "DWord fora da faixa: $Valor" }
      return $n
    }
    'QWord' {
      if ($Valor -is [long] -and $Valor -lt 0) { return ([BitConverter]::ToUInt64([BitConverter]::GetBytes([long]$Valor), 0)).ToString() }
      return ([uint64]$Valor).ToString()
    }
    'Binary' { return [Convert]::ToBase64String([byte[]]$Valor) }
    'MultiString' { return , ([string[]]@($Valor)) }
    default { return [string]$Valor }
  }
}

# Forma guardada no JSON -> objeto que o RegistryKey.SetValue aceita.
function ConvertFrom-ValorGuardado([string]$Tipo, $Guardado) {
  switch ($Tipo) {
    'DWord' { $n = [int64]$Guardado; if ($n -gt 2147483647) { $n -= 4294967296 }; return [int]$n }
    'QWord' { return [BitConverter]::ToInt64([BitConverter]::GetBytes([uint64][string]$Guardado), 0) }
    'Binary' { return , ([Convert]::FromBase64String([string]$Guardado)) }
    'MultiString' { return , ([string[]]@($Guardado)) }
    default { return [string]$Guardado }
  }
}

function Get-AssinaturaValor($Estado) {
  if (-not $Estado.Existe) { return '<ausente>' }
  return (ConvertTo-Json @($Estado.Tipo, $Estado.Valor) -Compress -Depth 4)
}

function Read-ValorRegistro([string]$Chave, [AllowEmptyString()][string]$Nome) {
  $p = ConvertTo-CaminhoRegistro $Chave
  $base = Open-Base $p.Hive
  try {
    $k = $base.OpenSubKey($p.Sub, $false)
    if (-not $k) { return [pscustomobject]@{ ChaveExiste = $false; Existe = $false; Tipo = $null; Valor = $null } }
    try {
      if ($k.GetValueNames() -notcontains $Nome) { return [pscustomobject]@{ ChaveExiste = $true; Existe = $false; Tipo = $null; Valor = $null } }
      $tipo = $k.GetValueKind($Nome).ToString()
      if ($script:TiposRegistro -notcontains $tipo) { throw "tipo de valor nao suportado ($tipo) em $Chave\$Nome" }
      $v = $k.GetValue($Nome, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
      return [pscustomobject]@{ ChaveExiste = $true; Existe = $true; Tipo = $tipo; Valor = (ConvertTo-ValorGuardado $tipo $v) }
    } finally { $k.Dispose() }
  } finally { $base.Dispose() }
}

# Primeira chave da cadeia que ainda nao existe (a que o ajuste vai criar), ou $null.
function Get-PrimeiraChaveAusente([string]$Chave) {
  $p = ConvertTo-CaminhoRegistro $Chave
  $partes = $p.Sub -split '\\'
  $base = Open-Base $p.Hive
  try {
    for ($i = 1; $i -le $partes.Count; $i++) {
      $sub = ($partes[0..($i - 1)] -join '\')
      $k = $base.OpenSubKey($sub, $false)
      if (-not $k) { return ($Chave.Substring(0, 6) + $sub) }
      $k.Dispose()
    }
    return $null
  } finally { $base.Dispose() }
}

function Write-ValorRegistro([string]$Chave, [AllowEmptyString()][string]$Nome, [string]$Tipo, $Guardado) {
  $p = ConvertTo-CaminhoRegistro $Chave
  $base = Open-Base $p.Hive
  try {
    $k = $base.CreateSubKey($p.Sub)
    if (-not $k) { throw "nao abriu $Chave para escrita" }
    try { $k.SetValue($Nome, (ConvertFrom-ValorGuardado $Tipo $Guardado), [Microsoft.Win32.RegistryValueKind]$Tipo) }
    finally { $k.Dispose() }
  } finally { $base.Dispose() }
}

function Remove-ValorRegistro([string]$Chave, [AllowEmptyString()][string]$Nome) {
  $p = ConvertTo-CaminhoRegistro $Chave
  $base = Open-Base $p.Hive
  try {
    $k = $base.OpenSubKey($p.Sub, $true)
    if (-not $k) { return }
    try { $k.DeleteValue($Nome, $false) } finally { $k.Dispose() }
  } finally { $base.Dispose() }
}

# Apaga as chaves que o ajuste criou, da mais funda ate a primeira criada, so se estiverem vazias.
function Remove-ChavesCriadas([string]$Chave, [string]$PrimeiraCriada) {
  if (-not $PrimeiraCriada) { return }
  $p = ConvertTo-CaminhoRegistro $Chave
  $topo = (ConvertTo-CaminhoRegistro $PrimeiraCriada).Sub
  if (-not ($p.Sub -eq $topo -or $p.Sub.StartsWith($topo + '\', [StringComparison]::OrdinalIgnoreCase))) { return }
  $base = Open-Base $p.Hive
  try {
    $atual = $p.Sub
    while ($true) {
      $k = $base.OpenSubKey($atual, $false)
      $subir = $true   # chave que ja sumiu: segue para a de cima
      if ($k) {
        try { $subir = ($k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0) } finally { $k.Dispose() }
        if ($subir) { $base.DeleteSubKey($atual, $false) }
      }
      if (-not $subir -or $atual.Length -le $topo.Length) { break }
      $atual = $atual.Substring(0, $atual.LastIndexOf('\'))
    }
  } finally { $base.Dispose() }
}

function Set-RegistroAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][string]$Chave,
    [Parameter(Mandatory)][AllowEmptyString()][ValidateLength(0, 255)][string]$Nome,
    [Parameter(Mandatory)]$Valor,
    [ValidateSet('String', 'ExpandString', 'DWord', 'QWord', 'Binary', 'MultiString')][string]$Tipo = 'DWord'
  )
  Assert-Lote $Lote
  $rotulo = "$Chave\$Nome"
  try {
    $antes = Read-ValorRegistro $Chave $Nome
    $depois = [pscustomobject]@{ Existe = $true; Tipo = $Tipo; Valor = (ConvertTo-ValorGuardado $Tipo $Valor) }
  } catch { return "FALHOU  $rotulo ($($_.Exception.Message))" }
  if ((Get-AssinaturaValor $antes) -eq (Get-AssinaturaValor $depois)) { return "ja      $rotulo" }

  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{
      tipo = 'registro'; id = $id; lote = $Lote; chave = $Chave; nome = $Nome
      existia = $antes.Existe; tipoAntes = $antes.Tipo; valorAntes = $antes.Valor
      chaveCriada = $(if ($antes.ChaveExiste) { $null } else { Get-PrimeiraChaveAusente $Chave })
      tipoDepois = $Tipo; valorDepois = $depois.Valor
    })
  try {
    Write-ValorRegistro $Chave $Nome $Tipo $depois.Valor
    $lido = Read-ValorRegistro $Chave $Nome
    if ((Get-AssinaturaValor $lido) -ne (Get-AssinaturaValor $depois)) { throw 'valor lido depois de gravar nao confere' }
    return "ok      $rotulo = $($depois.Valor)"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  $rotulo ($($_.Exception.Message))"
  }
}

# ---------------------------------------------------------------- servico

$script:InicioServico = @{
  Automatico = @{ Start = 2; Atrasado = 0; Ps = 'Automatic' }
  AutomaticoAtrasado = @{ Start = 2; Atrasado = 1; Ps = 'Automatic' }
  Manual = @{ Start = 3; Atrasado = $null; Ps = 'Manual' }
  Desativado = @{ Start = 4; Atrasado = $null; Ps = 'Disabled' }
}

function Get-EstadoServico([string]$Nome) {
  $chave = "HKLM:\SYSTEM\CurrentControlSet\Services\$Nome"
  $start = Read-ValorRegistro $chave 'Start'
  $atr = Read-ValorRegistro $chave 'DelayedAutostart'
  $svc = Get-Service -Name $Nome -ErrorAction SilentlyContinue
  return [pscustomobject]@{
    Start = $(if ($start.Existe) { [int]$start.Valor } else { $null })
    Atrasado = $(if ($atr.Existe) { [int]$atr.Valor } else { $null })
    Rodando = [bool]($svc -and $svc.Status -eq 'Running')
  }
}

function Set-InicioServico([string]$Nome, [int]$Start, $Atrasado) {
  $chave = "HKLM:\SYSTEM\CurrentControlSet\Services\$Nome"
  $ps = @{ 2 = 'Automatic'; 3 = 'Manual'; 4 = 'Disabled' }[$Start]
  $foi = $false
  if ($ps) { try { Set-Service -Name $Nome -StartupType $ps -ErrorAction Stop; $foi = $true } catch { $foi = $false } }
  # Servico de app MSIX (e boot/system 0/1) recusa o Set-Service: vai direto no registro.
  if (-not $foi) { Write-ValorRegistro $chave 'Start' 'DWord' $Start }
  if ($null -eq $Atrasado) { Remove-ValorRegistro $chave 'DelayedAutostart' }
  else { Write-ValorRegistro $chave 'DelayedAutostart' 'DWord' ([int]$Atrasado) }
}

function Set-ServicoAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][ValidatePattern('^[\w.\-]{1,256}$')][string]$Nome,
    [Parameter(Mandatory)][ValidateSet('Automatico', 'AutomaticoAtrasado', 'Manual', 'Desativado')][string]$Inicio,
    [switch]$Parar
  )
  Assert-Lote $Lote
  if (-not (Get-Service -Name $Nome -ErrorAction SilentlyContinue)) { return "nao ha  servico $Nome" }
  $alvo = $script:InicioServico[$Inicio]
  $antes = Get-EstadoServico $Nome
  # Atrasado so importa quando o servico e automatico.
  $atrasadoConfere = ($alvo.Start -ne 2) -or ([int]$antes.Atrasado -eq [int]$alvo.Atrasado)
  if ($antes.Start -eq $alvo.Start -and $atrasadoConfere -and -not ($Parar -and $antes.Rodando)) { return "ja      servico $Nome ($Inicio)" }

  $id = New-IdItem $Lote
  $atrasadoDepois = $(if ($alvo.Start -eq 2) { $alvo.Atrasado } else { $antes.Atrasado })
  Add-LinhaAjuste ([ordered]@{
      tipo = 'servico'; id = $id; lote = $Lote; nome = $Nome
      startAntes = $antes.Start; atrasadoAntes = $antes.Atrasado; rodavaAntes = $antes.Rodando
      startDepois = $alvo.Start; atrasadoDepois = $atrasadoDepois; parar = [bool]$Parar
    })
  try {
    Set-InicioServico $Nome $alvo.Start $atrasadoDepois
    if ($Parar -and $antes.Rodando) { Stop-Service -Name $Nome -Force -ErrorAction Stop }
    $depois = Get-EstadoServico $Nome
    if ($depois.Start -ne $alvo.Start) { throw "Start ficou $($depois.Start)" }
    return "ok      servico $Nome -> $Inicio$(if ($Parar) { ', parado' })"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  servico $Nome ($($_.Exception.Message))"
  }
}

# ---------------------------------------------------------------- tarefa agendada

function Set-TarefaAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][ValidatePattern('^\\')][string]$Caminho,
    [Parameter(Mandatory)][string]$Nome,
    [Parameter(Mandatory)][bool]$Habilitada
  )
  Assert-Lote $Lote
  $t = Get-ScheduledTask -TaskPath $Caminho -TaskName $Nome -ErrorAction SilentlyContinue
  if (-not $t) { return "nao ha  tarefa $Caminho$Nome" }
  $antes = $t.State -ne 'Disabled'
  if ($antes -eq $Habilitada) { return "ja      tarefa $Caminho$Nome" }
  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{ tipo = 'tarefa'; id = $id; lote = $Lote; caminho = $Caminho; nome = $Nome; habilitadaAntes = $antes; habilitadaDepois = $Habilitada })
  try {
    if ($Habilitada) { $t | Enable-ScheduledTask -ErrorAction Stop | Out-Null } else { $t | Disable-ScheduledTask -ErrorAction Stop | Out-Null }
    $agora = (Get-ScheduledTask -TaskPath $Caminho -TaskName $Nome).State -ne 'Disabled'
    if ($agora -ne $Habilitada) { throw 'estado nao mudou' }
    return "ok      tarefa $Caminho$Nome -> $(if ($Habilitada) { 'habilitada' } else { 'desabilitada' })"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  tarefa $Caminho$Nome ($($_.Exception.Message))"
  }
}

# ---------------------------------------------------------------- consultar e desfazer

function Get-RotuloItem($Item) {
  switch ($Item.tipo) {
    'registro' { return "$($Item.chave)\$($Item.nome)" }
    'servico' { return "servico $($Item.nome)" }
    default { return "tarefa $($Item.caminho)$($Item.nome)" }
  }
}

function Get-Ajustes {
  [CmdletBinding()]
  param([string]$Lote)
  $linhas = @(Read-LinhasAjuste)
  $fora = @{}
  foreach ($l in $linhas) { if ($l.tipo -in 'falhou', 'desfeito') { $fora[$l.id] = $l.tipo } }
  $itens = @($linhas | Where-Object { $_.tipo -in 'registro', 'servico', 'tarefa' })
  if ($Lote) {
    return $itens | Where-Object { $_.lote -eq $Lote } | ForEach-Object {
      $it = $_   # dentro do switch, $_ passa a ser o valor testado
      [pscustomobject]@{ Id = $it.id; Situacao = $(if ($fora.ContainsKey($it.id)) { $fora[$it.id] } else { 'aplicado' }); Alvo = (Get-RotuloItem $it) }
    }
  }
  return $linhas | Where-Object { $_.tipo -eq 'lote' } | ForEach-Object {
    $l = $_
    $doLote = @($itens | Where-Object { $_.lote -eq $l.lote })
    [pscustomobject]@{
      Lote = $l.lote; Quando = $l.quando; Descricao = $l.descricao; Ponto = $l.pontoRestauracao
      Itens = $doLote.Count
      Desfeitos = @($doLote | Where-Object { $fora[$_.id] -eq 'desfeito' }).Count
      Falhas = @($doLote | Where-Object { $fora[$_.id] -eq 'falhou' }).Count
    }
  }
}

function Get-AtualDoItem($Item) {
  switch ($Item.tipo) {
    'registro' { return (Get-AssinaturaValor (Read-ValorRegistro $Item.chave $Item.nome)) }
    'servico' { $e = Get-EstadoServico $Item.nome; return "$($e.Start)" }
    'tarefa' {
      $t = Get-ScheduledTask -TaskPath $Item.caminho -TaskName $Item.nome -ErrorAction SilentlyContinue
      if (-not $t) { return '<sem tarefa>' }
      return "$($t.State -ne 'Disabled')"
    }
  }
}

function Get-AssinaturasDoItem($Item) {
  switch ($Item.tipo) {
    'registro' {
      $a = [pscustomobject]@{ Existe = [bool]$Item.existia; Tipo = $Item.tipoAntes; Valor = $Item.valorAntes }
      $d = [pscustomobject]@{ Existe = $true; Tipo = $Item.tipoDepois; Valor = $Item.valorDepois }
      return @((Get-AssinaturaValor $a), (Get-AssinaturaValor $d))
    }
    'servico' { return @("$($Item.startAntes)", "$($Item.startDepois)") }
    'tarefa' { return @("$($Item.habilitadaAntes)", "$($Item.habilitadaDepois)") }
  }
}

function Restore-Item($Item) {
  switch ($Item.tipo) {
    'registro' {
      if ($Item.existia) { Write-ValorRegistro $Item.chave $Item.nome $Item.tipoAntes $Item.valorAntes }
      else { Remove-ValorRegistro $Item.chave $Item.nome; Remove-ChavesCriadas $Item.chave $Item.chaveCriada }
    }
    'servico' {
      if ($null -eq $Item.startAntes) { throw 'nao havia Start antes; nada a voltar' }
      Set-InicioServico $Item.nome ([int]$Item.startAntes) $Item.atrasadoAntes
      if ($Item.rodavaAntes -and -not (Get-EstadoServico $Item.nome).Rodando) {
        try { Start-Service -Name $Item.nome -ErrorAction Stop } catch { Write-Warning "servico $($Item.nome) voltou ao inicio de antes, mas nao ligou: $($_.Exception.Message)" }
      }
    }
    'tarefa' {
      $t = Get-ScheduledTask -TaskPath $Item.caminho -TaskName $Item.nome -ErrorAction Stop
      if ($Item.habilitadaAntes) { $t | Enable-ScheduledTask -ErrorAction Stop | Out-Null } else { $t | Disable-ScheduledTask -ErrorAction Stop | Out-Null }
    }
  }
}

function Undo-Ajuste {
  [CmdletBinding(DefaultParameterSetName = 'Lote')]
  param(
    [Parameter(ParameterSetName = 'Lote', Mandatory)][string]$Lote,
    [Parameter(ParameterSetName = 'Id', Mandatory)][ValidatePattern('^\d{8}-\d{6}-[0-9a-f]{4}#\d{1,5}$')][string]$Id,
    [Parameter(ParameterSetName = 'Ultimo', Mandatory)][switch]$Ultimo,
    # Volta mesmo que o valor tenha mudado depois do ajuste (por outro programa ou pessoa).
    [switch]$Forcar
  )
  $linhas = @(Read-LinhasAjuste)
  if ($Ultimo) {
    $ultimoLote = $linhas | Where-Object { $_.tipo -eq 'lote' } | Select-Object -Last 1
    if (-not $ultimoLote) { return 'nenhum lote registrado' }
    $Lote = $ultimoLote.lote
  }
  if ($Lote) { Assert-Lote $Lote }
  $fora = @{}
  foreach ($l in $linhas) { if ($l.tipo -in 'falhou', 'desfeito') { $fora[$l.id] = $true } }
  $itens = @($linhas | Where-Object {
      $_.tipo -in 'registro', 'servico', 'tarefa' -and -not $fora.ContainsKey($_.id) -and
      $(if ($Id) { $_.id -eq $Id } else { $_.lote -eq $Lote })
    })
  if (-not $itens.Count) { return 'nada a desfazer' }
  [array]::Reverse($itens)
  foreach ($it in $itens) {
    $rotulo = Get-RotuloItem $it
    try {
      $antes, $depois = Get-AssinaturasDoItem $it
      $atual = Get-AtualDoItem $it
      if ($atual -eq $antes) {
        Add-LinhaAjuste ([ordered]@{ tipo = 'desfeito'; id = $it.id; lote = $it.lote; quando = (Get-Date).ToString('o'); obs = 'ja estava como antes' })
        "ja      $rotulo (ja estava como antes)"; continue
      }
      if ($atual -ne $depois -and -not $Forcar) { "MUDOU   $rotulo mudou depois do ajuste; nao voltei (use -Forcar)"; continue }
      Restore-Item $it
      if ((Get-AtualDoItem $it) -ne $antes) { throw 'conferencia depois de voltar nao bate' }
      Add-LinhaAjuste ([ordered]@{ tipo = 'desfeito'; id = $it.id; lote = $it.lote; quando = (Get-Date).ToString('o') })
      "voltou  $rotulo"
    } catch { "FALHOU  $rotulo ($($_.Exception.Message))" }
  }
}

# ---------------------------------------------------------------- ponto de restauracao

function Test-Admin {
  ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-UltimoPonto {
  $p = @(Get-CimInstance -Namespace root/default -ClassName SystemRestore -OperationTimeoutSec 60 -ErrorAction SilentlyContinue)
  if (-not $p.Count) { return 0 }
  return [long](($p | Measure-Object -Property SequenceNumber -Maximum).Maximum)
}

class ProtecaoDesligadaException : System.Exception {
  ProtecaoDesligadaException([string]$m) : base($m) {}
}

# Cria um ponto de restauracao e devolve o numero dele. Passa por cima do limite de 1 por 24 h
# (zera SystemRestorePointCreationFrequency so durante a criacao e devolve o valor de antes).
function New-PontoRestauracao {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][ValidateLength(1, 200)][string]$Descricao,
    # Liga a protecao do disco do sistema se estiver desligada (usa ate 5% do disco por padrao do Windows).
    [switch]$LigarProtecao
  )
  if (-not (Test-Admin)) { throw 'ponto de restauracao precisa de administrador' }
  $desc = ($Descricao -replace '[\x00-\x1f]', ' ').Trim()
  $chaveSR = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
  $freqAntes = Read-ValorRegistro $chaveSR 'SystemRestorePointCreationFrequency'
  $antes = Get-UltimoPonto
  try {
    Write-ValorRegistro $chaveSR 'SystemRestorePointCreationFrequency' 'DWord' 0
    for ($tentativa = 1; $tentativa -le 2; $tentativa++) {
      $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName CreateRestorePoint -OperationTimeoutSec 600 -Arguments @{
        Description = $desc; RestorePointType = [uint32]12; EventType = [uint32]100
      }
      $rv = [uint32]$r.ReturnValue
      if ($rv -eq 0) { break }
      # 1058 / 0x80070422 (2147943458): servico desativado = protecao do sistema desligada.
      $desligada = $rv -in ([uint32]1058), ([uint32]2147943458)
      if ($desligada -and $LigarProtecao -and $tentativa -eq 1) {
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction Stop
        continue
      }
      if ($desligada) { throw [ProtecaoDesligadaException]::new("protecao do sistema desligada no $($env:SystemDrive) (codigo 0x{0:X8}); rode com -LigarProtecao" -f $rv) }
      throw ('o Windows recusou o ponto de restauracao (codigo 0x{0:X8})' -f $rv)
    }
  } finally {
    if ($freqAntes.Existe) { Write-ValorRegistro $chaveSR 'SystemRestorePointCreationFrequency' $freqAntes.Tipo $freqAntes.Valor }
    else { Remove-ValorRegistro $chaveSR 'SystemRestorePointCreationFrequency' }
  }
  # O ponto aparece na lista alguns segundos depois do "ok" (visto em 23/11: a 1a conferencia, imediata, nao o achou).
  $limite = (Get-Date).AddSeconds(90)
  do {
    $depois = Get-UltimoPonto
    if ($depois -gt $antes) { return $depois }
    Start-Sleep -Seconds 3
  } while ((Get-Date) -lt $limite)
  throw 'o Windows respondeu ok, mas nenhum ponto novo apareceu em 90 s (conferir com Get-ComputerRestorePoint)'
}

Export-ModuleMember -Function Get-ArquivoAjustes, Set-ArquivoAjustes, New-LoteAjuste, Set-RegistroAjuste,
  Set-ServicoAjuste, Set-TarefaAjuste, Get-Ajustes, Undo-Ajuste, New-PontoRestauracao, Test-Admin,
  Read-ValorRegistro
