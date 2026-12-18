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

function Remove-RegistroAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][string]$Chave,
    [Parameter(Mandatory)][AllowEmptyString()][ValidateLength(0, 255)][string]$Nome
  )
  Assert-Lote $Lote
  $rotulo = "$Chave\$Nome"
  try { $antes = Read-ValorRegistro $Chave $Nome }
  catch { return "FALHOU  $rotulo ($($_.Exception.Message))" }
  if (-not $antes.Existe) { return "ja      $rotulo (ausente)" }

  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{
      tipo = 'registro'; id = $id; lote = $Lote; chave = $Chave; nome = $Nome
      existia = $true; tipoAntes = $antes.Tipo; valorAntes = $antes.Valor
      removido = $true; tipoDepois = $null; valorDepois = $null
    })
  try {
    Remove-ValorRegistro $Chave $Nome
    $lido = Read-ValorRegistro $Chave $Nome
    if ($lido.Existe) { throw 'valor ainda existe depois de remover' }
    return "ok      $rotulo (removido)"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  $rotulo ($($_.Exception.Message))"
  }
}

function New-ChaveAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][string]$Chave
  )
  Assert-Lote $Lote
  try {
    $p = ConvertTo-CaminhoRegistro $Chave
    $ausente = Get-PrimeiraChaveAusente $Chave
  } catch { return "FALHOU  $Chave ($($_.Exception.Message))" }
  if (-not $ausente) { return "ja      $Chave" }

  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{ tipo = 'chave'; id = $id; lote = $Lote; chave = $Chave; chaveCriada = $ausente })
  try {
    $base = Open-Base $p.Hive
    try {
      $k = $base.CreateSubKey($p.Sub)
      if (-not $k) { throw "nao criou $Chave" }
      $k.Dispose()
    } finally { $base.Dispose() }
    if (Get-PrimeiraChaveAusente $Chave) { throw 'chave nao existe depois de criar' }
    return "ok      $Chave (criada)"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  $Chave ($($_.Exception.Message))"
  }
}

function Get-AssinaturaChave([string]$Chave) {
  $p = ConvertTo-CaminhoRegistro $Chave
  $base = Open-Base $p.Hive
  try {
    $k = $base.OpenSubKey($p.Sub, $false)
    if (-not $k) { return '<sem chave>' }
    try {
      $vals = @($k.GetValueNames() | Sort-Object | ForEach-Object {
          $n = $_
          $t = $k.GetValueKind($n).ToString()
          $v = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
          [ordered]@{ n = $n; t = $t; v = (ConvertTo-ValorGuardado $t $v) }
        })
      return (ConvertTo-Json @($vals) -Compress -Depth 5)
    } finally { $k.Dispose() }
  } finally { $base.Dispose() }
}

function Remove-ChaveAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][string]$Chave
  )
  Assert-Lote $Lote
  try { $p = ConvertTo-CaminhoRegistro $Chave }
  catch { return "FALHOU  $Chave ($($_.Exception.Message))" }

  $base = Open-Base $p.Hive
  $valores = New-Object System.Collections.Generic.List[object]
  try {
    $k = $base.OpenSubKey($p.Sub, $false)
    if (-not $k) { return "ja      $Chave (ausente)" }
    try {
      if ($k.SubKeyCount -gt 0) { return "FALHOU  $Chave tem subchaves; nao apago" }
      if ($k.ValueCount -gt 100) { return "FALHOU  $Chave tem $($k.ValueCount) valores (limite 100)" }
      foreach ($vn in ($k.GetValueNames() | Sort-Object)) {
        $t = $k.GetValueKind($vn).ToString()
        if ($script:TiposRegistro -notcontains $t) { return "FALHOU  $Chave\$vn tipo nao suportado ($t)" }
        $v = $k.GetValue($vn, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $valores.Add([ordered]@{ nome = $vn; tipo = $t; valor = (ConvertTo-ValorGuardado $t $v) })
      }
    } finally { $k.Dispose() }
  } finally { $base.Dispose() }

  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{ tipo = 'chaveRemovida'; id = $id; lote = $Lote; chave = $Chave; valores = $valores.ToArray() })
  try {
    $base2 = Open-Base $p.Hive
    try { $base2.DeleteSubKey($p.Sub, $false) } finally { $base2.Dispose() }
    if (-not (Get-PrimeiraChaveAusente $Chave)) { throw 'chave ainda existe depois de apagar' }
    return "ok      $Chave (removida)"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  $Chave ($($_.Exception.Message))"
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
    # Nome de servico pode ter espaco ("Apple Mobile Device Service"); continua sem \ (vai no caminho do registro) nem curinga.
    [Parameter(Mandatory)][ValidateLength(1, 256)][ValidatePattern('^[\w.\-]+( [\w.\-]+)*$')][string]$Nome,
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

function Get-TarefaCom([string]$Caminho, [string]$Nome) {
  $svc = New-Object -ComObject Schedule.Service
  $svc.Connect()
  $pasta = $Caminho.TrimEnd('\')
  if (-not $pasta) { $pasta = '\' }
  $folder = $svc.GetFolder($pasta)
  $task = $folder.GetTask($Nome)
  return [pscustomobject]@{ Folder = $folder; Task = $task; Habilitada = [bool]$task.Enabled }
}

function Set-TarefaCom([string]$Caminho, [string]$Nome, [bool]$Habilitada) {
  $info = Get-TarefaCom $Caminho $Nome
  $info.Task.Enabled = $Habilitada
  $reler = $info.Folder.GetTask($Nome)
  if ([bool]$reler.Enabled -ne $Habilitada) { throw 'estado nao mudou via COM' }
}

function Set-TarefaAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][ValidatePattern('^\\')][string]$Caminho,
    [Parameter(Mandatory)][string]$Nome,
    [Parameter(Mandatory)][bool]$Habilitada
  )
  Assert-Lote $Lote
  $viaCom = $false
  $t = Get-ScheduledTask -TaskPath $Caminho -TaskName $Nome -ErrorAction SilentlyContinue
  if ($t) {
    $antes = $t.State -ne 'Disabled'
  } else {
    try {
      $comInfo = Get-TarefaCom $Caminho $Nome
      $antes = $comInfo.Habilitada
      $viaCom = $true
    } catch {
      return "nao ha  tarefa $Caminho$Nome"
    }
  }
  if ($antes -eq $Habilitada) { return "ja      tarefa $Caminho$Nome" }
  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{ tipo = 'tarefa'; id = $id; lote = $Lote; caminho = $Caminho; nome = $Nome; habilitadaAntes = $antes; habilitadaDepois = $Habilitada })
  try {
    if (-not $viaCom) {
      try {
        if ($Habilitada) { $t | Enable-ScheduledTask -ErrorAction Stop | Out-Null } else { $t | Disable-ScheduledTask -ErrorAction Stop | Out-Null }
        $agora = (Get-ScheduledTask -TaskPath $Caminho -TaskName $Nome).State -ne 'Disabled'
        if ($agora -ne $Habilitada) { throw 'estado nao mudou' }
        return "ok      tarefa $Caminho$Nome -> $(if ($Habilitada) { 'habilitada' } else { 'desabilitada' })"
      } catch {
        $viaCom = $true
      }
    }
    Set-TarefaCom $Caminho $Nome $Habilitada
    return "ok      tarefa $Caminho$Nome -> $(if ($Habilitada) { 'habilitada' } else { 'desabilitada' }) (via COM)"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  tarefa $Caminho$Nome ($($_.Exception.Message))"
  }
}

# ---------------------------------------------------------------- consultar e desfazer

function Get-RotuloItem($Item) {
  switch ($Item.tipo) {
    'registro' { return "$($Item.chave)\$($Item.nome)" }
    'chave' { return "chave $($Item.chave)" }
    'chaveRemovida' { return "chave $($Item.chave)" }
    'servico' { return "servico $($Item.nome)" }
    'escopoBusca' { return "escopo $($Item.url)" }
    default { return "tarefa $($Item.caminho)$($Item.nome)" }
  }
}

function Get-Ajustes {
  [CmdletBinding()]
  param([string]$Lote)
  $linhas = @(Read-LinhasAjuste)
  $fora = @{}
  foreach ($l in $linhas) { if ($l.tipo -in 'falhou', 'desfeito') { $fora[$l.id] = $l.tipo } }
  $itens = @($linhas | Where-Object { $_.tipo -in 'registro', 'chave', 'chaveRemovida', 'servico', 'tarefa', 'escopoBusca' })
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
    'chave' { return $(if (Get-PrimeiraChaveAusente $Item.chave) { '<sem chave>' } else { '<chave>' }) }
    'chaveRemovida' { return (Get-AssinaturaChave $Item.chave) }
    'servico' { $e = Get-EstadoServico $Item.nome; return "$($e.Start)" }
    'tarefa' {
      $t = Get-ScheduledTask -TaskPath $Item.caminho -TaskName $Item.nome -ErrorAction SilentlyContinue
      if (-not $t) { return '<sem tarefa>' }
      return "$($t.State -ne 'Disabled')"
    }
    'escopoBusca' { return "$(Get-EscopoBuscaIncluido -Url $Item.url)" }
  }
}

function Get-AssinaturasDoItem($Item) {
  switch ($Item.tipo) {
    'registro' {
      $a = [pscustomobject]@{ Existe = [bool]$Item.existia; Tipo = $Item.tipoAntes; Valor = $Item.valorAntes }
      $rem = ($Item.PSObject.Properties.Name -contains 'removido') -and [bool]$Item.removido
      $d = if ($rem) { [pscustomobject]@{ Existe = $false; Tipo = $null; Valor = $null } }
           else { [pscustomobject]@{ Existe = $true; Tipo = $Item.tipoDepois; Valor = $Item.valorDepois } }
      return @((Get-AssinaturaValor $a), (Get-AssinaturaValor $d))
    }
    'chave' { return @('<sem chave>', '<chave>') }
    'chaveRemovida' {
      $vals = @($Item.valores | Sort-Object nome | ForEach-Object { [ordered]@{ n = $_.nome; t = $_.tipo; v = $_.valor } })
      return @((ConvertTo-Json @($vals) -Compress -Depth 5), '<sem chave>')
    }
    'servico' { return @("$($Item.startAntes)", "$($Item.startDepois)") }
    'tarefa' { return @("$($Item.habilitadaAntes)", "$($Item.habilitadaDepois)") }
    'escopoBusca' { return @("$($Item.incluirAntes)", "$($Item.incluirDepois)") }
  }
}

function Restore-Item($Item) {
  switch ($Item.tipo) {
    'registro' {
      if ($Item.existia) { Write-ValorRegistro $Item.chave $Item.nome $Item.tipoAntes $Item.valorAntes }
      else { Remove-ValorRegistro $Item.chave $Item.nome; Remove-ChavesCriadas $Item.chave $Item.chaveCriada }
    }
    'chave' { Remove-ChavesCriadas $Item.chave $Item.chaveCriada }
    'chaveRemovida' {
      $p = ConvertTo-CaminhoRegistro $Item.chave
      $base = Open-Base $p.Hive
      try { $k = $base.CreateSubKey($p.Sub); if ($k) { $k.Dispose() } } finally { $base.Dispose() }
      foreach ($v in @($Item.valores)) { Write-ValorRegistro $Item.chave $v.nome $v.tipo $v.valor }
    }
    'servico' {
      if ($null -eq $Item.startAntes) { throw 'nao havia Start antes; nada a voltar' }
      Set-InicioServico $Item.nome ([int]$Item.startAntes) $Item.atrasadoAntes
      if ($Item.rodavaAntes -and -not (Get-EstadoServico $Item.nome).Rodando) {
        try { Start-Service -Name $Item.nome -ErrorAction Stop } catch { Write-Warning "servico $($Item.nome) voltou ao inicio de antes, mas nao ligou: $($_.Exception.Message)" }
      }
    }
    'tarefa' {
      try {
        $t = Get-ScheduledTask -TaskPath $Item.caminho -TaskName $Item.nome -ErrorAction Stop
        if ($Item.habilitadaAntes) { $t | Enable-ScheduledTask -ErrorAction Stop | Out-Null } else { $t | Disable-ScheduledTask -ErrorAction Stop | Out-Null }
      } catch {
        Set-TarefaCom $Item.caminho $Item.nome ([bool]$Item.habilitadaAntes)
      }
    }
    'escopoBusca' { Restore-EscopoBusca -Item $Item }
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
      $_.tipo -in 'registro', 'chave', 'chaveRemovida', 'servico', 'tarefa', 'escopoBusca' -and -not $fora.ContainsKey($_.id) -and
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

function Test-Ajustes {
  [CmdletBinding()]
  param([string]$Lote)
  if ($Lote) { Assert-Lote $Lote }
  $linhas = @(Read-LinhasAjuste)
  $fora = @{}
  foreach ($l in $linhas) { if ($l.tipo -in 'falhou', 'desfeito') { $fora[$l.id] = $true } }
  $itens = @($linhas | Where-Object {
      $_.tipo -in 'registro', 'chave', 'chaveRemovida', 'servico', 'tarefa', 'escopoBusca' -and
      -not $fora.ContainsKey($_.id) -and
      (-not $Lote -or $_.lote -eq $Lote)
    })
  foreach ($it in $itens) {
    $rotulo = Get-RotuloItem $it
    $sit = $null
    try {
      $antes, $depois = Get-AssinaturasDoItem $it
      $atual = Get-AtualDoItem $it
      $sit = if ($atual -eq $depois) { 'aplicado' } elseif ($atual -eq $antes) { 'revertido' } else { 'mudou' }
    } catch {
      $sit = "erro: $($_.Exception.Message)"
    }
    [pscustomobject]@{ Id = $it.id; Lote = $it.lote; Alvo = $rotulo; Situacao = $sit }
  }
}

# ---------------------------------------------------------------- arquivos e pacotes

function Remove-ArquivosDiretos {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Pasta,
    [Parameter(Mandatory)][string]$Padrao
  )
  # API do .NET, nunca Get-ChildItem: em pasta do sistema ele ja derrubou um PC (licoes R16b).
  $dirInfo = New-Object IO.DirectoryInfo $Pasta
  if (-not $dirInfo.Exists) { return @("nao ha  $Pasta") }
  if ($dirInfo.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    return @("FALHOU  $Pasta e reparse point; nao apago")
  }
  $apagados = 0
  $saidas = New-Object System.Collections.Generic.List[string]
  foreach ($arq in @($dirInfo.GetFiles($Padrao, [IO.SearchOption]::TopDirectoryOnly))) {
    if ($arq.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      $saidas.Add("pulado  $($arq.FullName) (reparse point)")
      continue
    }
    try {
      $arq.Delete()
      $apagados++
      $saidas.Add("ok      apagado $($arq.FullName)")
    } catch {
      $saidas.Add("FALHOU  $($arq.FullName) ($($_.Exception.Message))")
    }
  }
  $saidas.Add("total   $apagados arquivo(s) apagado(s) em $Pasta")
  return $saidas.ToArray()
}

function Test-FamiliaPacote {
  [CmdletBinding()]
  param([AllowEmptyString()][string]$Familia)
  if ([string]::IsNullOrEmpty($Familia)) { return $false }
  return [bool]($Familia -cmatch '^[A-Za-z0-9][A-Za-z0-9.\-]{0,99}_[a-z0-9]{13}$')
}

# ---------------------------------------------------------------- motor de extras

function Test-ExtraItemAplicavel($It) {
  if ($It['SoSeExistir'] -and -not (Test-Path -LiteralPath $It['K'])) { return $false }
  if ($It['SoSeExistirChave'] -and -not (Test-Path -LiteralPath $It['SoSeExistirChave'])) { return $false }
  return $true
}

function Test-ExtraItemAplicado($It) {
  $op = if ($It['Op']) { $It['Op'] } else { 'Valor' }
  switch ($op) {
    'CriarChave' { return [bool](-not (Get-PrimeiraChaveAusente $It['K'])) }
    'ApagarChave' { return [bool](Get-PrimeiraChaveAusente $It['K']) }
    'Remover' { $v = Read-ValorRegistro $It['K'] $It['N']; return (-not $v.Existe) }
    default {
      $tipo = if ($It['T']) { $It['T'] } else { 'DWord' }
      $v = Read-ValorRegistro $It['K'] $It['N']
      if (-not $v.Existe -or $v.Tipo -ne $tipo) { return $false }
      $esperado = ConvertTo-ValorGuardado $tipo $It['V']
      return ((Get-AssinaturaValor $v) -eq (Get-AssinaturaValor ([pscustomobject]@{ Existe = $true; Tipo = $tipo; Valor = $esperado })))
    }
  }
}

# Nomes de extras como o usuario passou: chamado por "powershell -File", "-Extras A,B" chega como UM texto
# ("A,B") e nao como lista (licoes R12). Aceita os dois jeitos e confere cada nome contra o catalogo.
function Resolve-NomesExtras {
  [CmdletBinding()]
  param([Parameter(Mandatory)]$Catalogo, [string[]]$Nomes)
  $saida = New-Object System.Collections.Generic.List[string]
  foreach ($bruto in @($Nomes)) {
    foreach ($n in ("$bruto" -split ',')) {
      $n = $n.Trim()
      if (-not $n) { continue }
      $achado = @($Catalogo.Keys | Where-Object { $_ -eq $n })
      if (-not $achado.Count) { throw "extra desconhecido: $n (validos: $(@($Catalogo.Keys) -join ', '))" }
      if (-not $saida.Contains($achado[0])) { $saida.Add($achado[0]) }
    }
  }
  if ($saida.Count -gt 50) { throw 'mais de 50 extras num lote' }
  return $saida.ToArray()
}

function Get-EstadoExtras {
  [CmdletBinding()]
  param([Parameter(Mandatory)]$Catalogo)
  foreach ($nome in $Catalogo.Keys) {
    $e = $Catalogo[$nome]
    if (-not (& $e.Condicao)) { "{0,-24} nao se aplica: {1}" -f $nome, $e.Motivo; continue }
    $aplic = @($e.Itens | Where-Object { Test-ExtraItemAplicavel $_ })
    if (-not $aplic.Count) { "{0,-24} nada neste PC" -f $nome; continue }
    $feitos = @($aplic | Where-Object { Test-ExtraItemAplicado $_ }).Count
    $estado = if ($feitos -eq $aplic.Count) { 'aplicado' } elseif ($feitos) { "parcial ($feitos de $($aplic.Count))" } else { 'nao aplicado' }
    "{0,-24} {1}" -f $nome, $estado
  }
}

function Invoke-Extras {
  [CmdletBinding()]
  param(
    [string]$Lote,
    [Parameter(Mandatory)]$Catalogo,
    [string[]]$Nomes,
    [switch]$Simular,
    [switch]$PularPoliticasHklm
  )
  if (-not $Simular) { Assert-Lote $Lote }
  foreach ($nome in @($Nomes)) {
    if (-not $nome) { continue }
    $e = $Catalogo[$nome]
    "== Extra: $nome"
    if (-not (& $e.Condicao)) { "pulado  $nome nao se aplica: $($e.Motivo)"; continue }
    foreach ($it in $e.Itens) {
      if ($PularPoliticasHklm -and ($it.K -like 'HKLM:\SOFTWARE\Policies\*')) {
        $rot = if ($it.ContainsKey('N') -and $it.N) { "$($it.K)\$($it.N)" } else { $it.K }
        "pulado  $rot (PC gerenciado)"
        continue
      }
      if (-not (Test-ExtraItemAplicavel $it)) { "nao ha  $($it.K)"; continue }
      $op = if ($it['Op']) { $it['Op'] } else { 'Valor' }
      if ($Simular) {
        if (Test-ExtraItemAplicado $it) {
          $rot = if ($op -in 'CriarChave', 'ApagarChave') { $it.K } else { "$($it.K)\$($it.N)" }
          "ja      $rot"
          continue
        }
        switch ($op) {
          'CriarChave' { "mudaria $($it.K): <sem chave> -> <chave>" }
          'ApagarChave' { "mudaria $($it.K): <chave> -> <sem chave>" }
          'Remover' {
            $v = Read-ValorRegistro $it.K $it.N
            "mudaria $($it.K)\$($it.N): $($v.Valor) -> <ausente>"
          }
          default {
            $v = Read-ValorRegistro $it.K $it.N
            $atual = if ($v.Existe) { "$($v.Valor)" } else { '<ausente>' }
            "mudaria $($it.K)\$($it.N): $atual -> $($it.V)"
          }
        }
        continue
      }
      switch ($op) {
        'CriarChave' { New-ChaveAjuste -Lote $Lote -Chave $it.K }
        'ApagarChave' { Remove-ChaveAjuste -Lote $Lote -Chave $it.K }
        'Remover' { Remove-RegistroAjuste -Lote $Lote -Chave $it.K -Nome $it.N }
        default {
          $tipo = if ($it['T']) { $it['T'] } else { 'DWord' }
          Set-RegistroAjuste -Lote $Lote -Chave $it.K -Nome $it.N -Valor $it.V -Tipo $tipo
        }
      }
    }
  }
}

# ---------------------------------------------------------------- PC gerenciado

function Get-PcGerenciado {
  $motivos = New-Object System.Collections.Generic.List[string]
  $addMotivo = {
    param([string]$m)
    if ($motivos -notcontains $m) { $motivos.Add($m) }
  }
  try {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    if ($cs -and $cs.PartOfDomain) { & $addMotivo 'dominio' }
  } catch { }

  $dsreg = Join-Path $env:SystemRoot 'System32\dsregcmd.exe'
  if (Test-Path -LiteralPath $dsreg) {
    try {
      $psi = New-Object System.Diagnostics.ProcessStartInfo
      $psi.FileName = $dsreg
      $psi.Arguments = '/status'
      $psi.RedirectStandardOutput = $true
      $psi.RedirectStandardError = $true
      $psi.UseShellExecute = $false
      $psi.CreateNoWindow = $true
      $proc = [System.Diagnostics.Process]::Start($psi)
      $out = $proc.StandardOutput.ReadToEnd()
      if ($proc.WaitForExit(5000)) {
        foreach ($linha in ($out -split "`r?`n")) {
          if ($linha -match '^\s*AzureAdJoined\s*:\s*YES\s*$') { & $addMotivo 'Entra ID' }
          elseif ($linha -match '^\s*DomainJoined\s*:\s*YES\s*$') { & $addMotivo 'dominio' }
        }
      } else {
        try { $proc.Kill() } catch { }
      }
      $proc.Dispose()
    } catch { }
  }

  try {
    $base = Open-Base ([Microsoft.Win32.RegistryHive]::LocalMachine)
    try {
      $enr = $base.OpenSubKey('SOFTWARE\Microsoft\Enrollments', $false)
      if ($enr) {
        try {
          foreach ($sub in $enr.GetSubKeyNames()) {
            $sk = $enr.OpenSubKey($sub, $false)
            if (-not $sk) { continue }
            try {
              $st = $sk.GetValue('EnrollmentState', $null)
              $pidVal = $sk.GetValue('ProviderID', $null)
              if ($null -ne $st -and [int]$st -eq 1 -and -not [string]::IsNullOrWhiteSpace([string]$pidVal)) {
                & $addMotivo 'MDM'
                break
              }
            } finally { $sk.Dispose() }
          }
        } finally { $enr.Dispose() }
      }
    } finally { $base.Dispose() }
  } catch { }

  return [pscustomobject]@{
    Gerenciado = ($motivos.Count -gt 0)
    Motivos    = @($motivos.ToArray())
  }
}

function Test-PoliticaGerenciada([string]$Chave, [bool]$PcGerenciado, [bool]$MesmoGerenciado) {
  return ($PcGerenciado -and -not $MesmoGerenciado -and ($Chave -like 'HKLM:\SOFTWARE\Policies\*'))
}

# ---------------------------------------------------------------- escopo de busca (Windows Search)

function Initialize-InteropBusca {
  if ('WinSearchInterop.SearchHelper' -as [type]) { return }
  $codigo = @'
using System;
using System.Runtime.InteropServices;

namespace WinSearchInterop {
  [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF53"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface ISearchScopeRule {
    void get_PatternOrURL([MarshalAs(UnmanagedType.LPWStr)] out string ppszPatternOrURL);
    void get_IsIncluded([MarshalAs(UnmanagedType.Bool)] out bool pfIsIncluded);
    void get_IsDefault([MarshalAs(UnmanagedType.Bool)] out bool pfIsDefault);
    void get_FollowFlags(out uint pfFollowFlags);
  }

  [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF54"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface IEnumSearchScopeRules {
    [PreserveSig]
    int Next(uint celt, [MarshalAs(UnmanagedType.Interface)] out ISearchScopeRule pprgelt, out uint pceltFetched);
    void Skip(uint celt);
    void Reset();
    void Clone(out IEnumSearchScopeRules ppenum);
  }

  [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF55"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface ISearchCrawlScopeManager {
    void AddDefaultScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] bool fInclude, uint fFollowFlags);
    void AddRoot(IntPtr pSearchRoot);
    void RemoveRoot([MarshalAs(UnmanagedType.LPWStr)] string pszURL);
    void EnumerateRoots(out IntPtr ppSearchRoots);
    void AddHierarchicalScope([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] bool fInclude, [MarshalAs(UnmanagedType.Bool)] bool fDefault, [MarshalAs(UnmanagedType.Bool)] bool fOverrideChildren);
    void AddUserScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] bool fInclude, [MarshalAs(UnmanagedType.Bool)] bool fOverrideChildren, uint fFollowFlags);
    void RemoveScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszRule);
    void EnumerateScopeRules(out IEnumSearchScopeRules ppSearchScopeRules);
    void HasParentScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] out bool pfHasParentRule);
    void HasChildScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] out bool pfHasChildRule);
    void IncludedInCrawlScope([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] out bool pfIsIncluded);
    void IncludedInCrawlScopeEx([MarshalAs(UnmanagedType.LPWStr)] string pszURL, [MarshalAs(UnmanagedType.Bool)] out bool pfIsIncluded, out int pReason);
    void RevertToDefaultScopes();
    void SaveAll();
    void GetParentScopeVersionId([MarshalAs(UnmanagedType.LPWStr)] string pszURL, out int plScopeId);
    void RemoveDefaultScopeRule([MarshalAs(UnmanagedType.LPWStr)] string pszURL);
  }

  [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF50"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface ISearchCatalogManager {
    void get_Name([MarshalAs(UnmanagedType.LPWStr)] out string pszName);
    void GetParameter([MarshalAs(UnmanagedType.LPWStr)] string pszName, out IntPtr ppValue);
    void SetParameter([MarshalAs(UnmanagedType.LPWStr)] string pszName, IntPtr pValue);
    void GetCatalogStatus(out int pStatus, out int pPausedReason);
    void Reset();
    void Reindex();
    void ReindexMatchingURLs([MarshalAs(UnmanagedType.LPWStr)] string pszPattern);
    void ReindexSearchRoot([MarshalAs(UnmanagedType.LPWStr)] string pszRootURL);
    void put_ConnectTimeout(uint dwConnectTimeout);
    void get_ConnectTimeout(out uint pdwConnectTimeout);
    void put_DataTimeout(uint dwDataTimeout);
    void get_DataTimeout(out uint pdwDataTimeout);
    void NumberOfItems(out int plCount);
    void NumberOfItemsToIndex(out int plIncrementalCount, out int plNotificationQueue, out int plHighPriorityQueue);
    void URLBeingIndexed([MarshalAs(UnmanagedType.LPWStr)] out string pszUrl);
    void GetURLIndexingState([MarshalAs(UnmanagedType.LPWStr)] string pszURL, out uint pdwState);
    void GetPersistentItemsChangedSink(out IntPtr ppISearchPersistentItemsChangedSink);
    void RegisterViewForNotification([MarshalAs(UnmanagedType.LPWStr)] string pszView, IntPtr pViewChangedSink, out uint pdwCookie);
    void GetItemsChangedSink(IntPtr pISearchNotifyInlineSite, ref Guid riid, out IntPtr ppv, out Guid pGUIDCatalogReset, out Guid pGUIDCheckPoint);
    void UnregisterViewForNotification(uint dwCookie);
    void SetExtension([MarshalAs(UnmanagedType.LPWStr)] string pszExtensionId, IntPtr pExtension, uint dwLength);
    void GetExtension([MarshalAs(UnmanagedType.LPWStr)] string pszExtensionId, out IntPtr ppExtension, out uint pdwLength);
    void GetQueryHelper(out IntPtr ppSearchQueryHelper);
    void put_DiacriticSensitivity([MarshalAs(UnmanagedType.Bool)] bool fDiacriticSensitivity);
    void get_DiacriticSensitivity([MarshalAs(UnmanagedType.Bool)] out bool pfDiacriticSensitivity);
    void GetCrawlScopeManager(out ISearchCrawlScopeManager ppSearchCrawlScopeManager);
  }

  [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF69"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface ISearchManager {
    void GetIndexerVersionStr([MarshalAs(UnmanagedType.LPWStr)] out string ppszVersionString);
    void GetIndexerVersion(out uint pdwMajor, out uint pdwMinor);
    void GetParameter([MarshalAs(UnmanagedType.LPWStr)] string pszName, out IntPtr ppValue);
    void SetParameter([MarshalAs(UnmanagedType.LPWStr)] string pszName, IntPtr pValue);
    void get_ProxyName([MarshalAs(UnmanagedType.LPWStr)] out string ppszProxyName);
    void get_BypassList([MarshalAs(UnmanagedType.LPWStr)] out string ppszBypassList);
    void SetProxy(int sUseProxy, [MarshalAs(UnmanagedType.Bool)] bool fLocalByPassProxy, uint dwPortNumber, [MarshalAs(UnmanagedType.LPWStr)] string pszProxyName, [MarshalAs(UnmanagedType.LPWStr)] string pszByPassList);
    void GetCatalog([MarshalAs(UnmanagedType.LPWStr)] string pszCatalog, out ISearchCatalogManager ppCatalogManager);
    void get_UserAgent([MarshalAs(UnmanagedType.LPWStr)] out string ppszUserAgent);
    void put_UserAgent([MarshalAs(UnmanagedType.LPWStr)] string pszUserAgent);
    void get_UseProxy(out int pUseProxy);
    void get_LocalBypass([MarshalAs(UnmanagedType.Bool)] out bool pfLocalBypass);
    void get_PortNumber(out uint pdwPortNumber);
  }

  [ComImport, Guid("7D096C5F-AC08-4F1F-BEB7-5C22C517CE39")]
  public class CSearchManager {}

  public static class SearchHelper {
    public static ISearchManager CreateManager() {
      return (ISearchManager)(new CSearchManager());
    }
    public static string GetIndexerVersionStr() {
      string v;
      CreateManager().GetIndexerVersionStr(out v);
      return v;
    }
    public static string GetCatalogName(string catalog) {
      ISearchCatalogManager cat;
      CreateManager().GetCatalog(catalog, out cat);
      string name;
      cat.get_Name(out name);
      return name;
    }
    public static ISearchCrawlScopeManager GetCrawlScopeManager(string catalog) {
      ISearchCatalogManager cat;
      CreateManager().GetCatalog(catalog, out cat);
      ISearchCrawlScopeManager csm;
      cat.GetCrawlScopeManager(out csm);
      return csm;
    }
    public static bool IncludedInCrawlScope(string url) {
      bool inc;
      GetCrawlScopeManager("SystemIndex").IncludedInCrawlScope(url, out inc);
      return inc;
    }
    public static void SetUserScopeRule(string url, bool include) {
      ISearchCrawlScopeManager csm = GetCrawlScopeManager("SystemIndex");
      csm.AddUserScopeRule(url, include, true, 0);
      csm.SaveAll();
    }
    public static void RemoveScopeRule(string url) {
      ISearchCrawlScopeManager csm = GetCrawlScopeManager("SystemIndex");
      csm.RemoveScopeRule(url);
      csm.SaveAll();
    }
    public static System.Collections.Generic.List<object[]> GetUserScopeRules() {
      ISearchCrawlScopeManager csm = GetCrawlScopeManager("SystemIndex");
      IEnumSearchScopeRules en;
      csm.EnumerateScopeRules(out en);
      var list = new System.Collections.Generic.List<object[]>();
      if (en == null) return list;
      while (true) {
        ISearchScopeRule rule;
        uint fetched;
        int hr = en.Next(1, out rule, out fetched);
        if (hr != 0 || fetched == 0 || rule == null) break;
        bool isDef;
        rule.get_IsDefault(out isDef);
        if (isDef) continue;
        string url;
        bool inc;
        bool noEscopo;
        rule.get_PatternOrURL(out url);
        rule.get_IsIncluded(out inc);
        csm.IncludedInCrawlScope(url, out noEscopo);
        list.Add(new object[] { url, inc, noEscopo });
      }
      return list;
    }
  }
}
'@
  Add-Type -TypeDefinition $codigo -Language CSharp
}

function Test-InteropBusca {
  try {
    Initialize-InteropBusca
    $ver = [WinSearchInterop.SearchHelper]::GetIndexerVersionStr()
    if ([string]::IsNullOrWhiteSpace($ver)) { return $false }
    $nomeCat = [WinSearchInterop.SearchHelper]::GetCatalogName('SystemIndex')
    if ($nomeCat -ne 'SystemIndex') { return $false }
    $csm = [WinSearchInterop.SearchHelper]::GetCrawlScopeManager('SystemIndex')
    if ($null -eq $csm) { return $false }
    if (-not [WinSearchInterop.SearchHelper]::IncludedInCrawlScope('file:///C:\Users\')) { return $false }
    if ([WinSearchInterop.SearchHelper]::IncludedInCrawlScope('file:///C:\Windows\')) { return $false }
    return $true
  } catch {
    return $false
  }
}

function Get-EscopoBuscaIncluido([Parameter(Mandatory)][string]$Url) {
  Initialize-InteropBusca
  return [bool]([WinSearchInterop.SearchHelper]::IncludedInCrawlScope($Url))
}

function Get-RegrasUsuarioBusca {
  Initialize-InteropBusca
  $regras = New-Object System.Collections.Generic.List[object]
  foreach ($item in [WinSearchInterop.SearchHelper]::GetUserScopeRules()) {
    $regras.Add([pscustomobject]@{
        Url      = [string]$item[0]
        Incluir  = [bool]$item[1]
        NoEscopo = [bool]$item[2]
      })
  }
  return @($regras.ToArray())
}

# Toda escrita no indice passa pela autoconferencia, inclusive o desfazer: com um metodo fora de ordem
# na vtable, o "SaveAll" chamaria o RevertToDefaultScopes (visto em 09/12/2026, barrado por ela).
function Assert-InteropBusca {
  if (-not (Test-InteropBusca)) { throw 'interop do indice nao confere; nada foi mudado' }
}

function Set-EscopoBuscaCom([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)][bool]$Incluir) {
  Assert-InteropBusca
  [WinSearchInterop.SearchHelper]::SetUserScopeRule($Url, $Incluir)
}

function Remove-EscopoBuscaCom([Parameter(Mandatory)][string]$Url) {
  Assert-InteropBusca
  [WinSearchInterop.SearchHelper]::RemoveScopeRule($Url)
}

function Restore-EscopoBusca($Item) {
  if ($Item.tinhaRegraUsuario) {
    Set-EscopoBuscaCom -Url $Item.url -Incluir ([bool]$Item.incluirAntes)
  } else {
    Remove-EscopoBuscaCom -Url $Item.url
  }
}

function Set-EscopoBuscaAjuste {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][string]$Lote,
    [Parameter(Mandatory)][string]$Url,
    [Parameter(Mandatory)][bool]$Incluir
  )
  Assert-Lote $Lote
  $antes = Get-EscopoBuscaIncluido -Url $Url
  if ($antes -eq $Incluir) {
    return "ja      escopo $Url ($(if ($Incluir) { 'incluido' } else { 'excluido' }))"
  }
  $tinhaRegra = $false
  foreach ($r in @(Get-RegrasUsuarioBusca)) {
    if ($r.Url -ieq $Url) { $tinhaRegra = $true; break }
  }
  $id = New-IdItem $Lote
  Add-LinhaAjuste ([ordered]@{
      tipo = 'escopoBusca'; id = $id; lote = $Lote; url = $Url
      incluirAntes = $antes; incluirDepois = $Incluir; tinhaRegraUsuario = $tinhaRegra
    })
  try {
    Set-EscopoBuscaCom -Url $Url -Incluir $Incluir
    $agora = Get-EscopoBuscaIncluido -Url $Url
    if ($agora -ne $Incluir) { throw 'escopo nao mudou apos SaveAll' }
    return "ok      escopo $Url -> $(if ($Incluir) { 'incluido' } else { 'excluido' })"
  } catch {
    Add-LinhaAjuste ([ordered]@{ tipo = 'falhou'; id = $id; lote = $Lote; motivo = $_.Exception.Message })
    return "FALHOU  escopo $Url ($($_.Exception.Message))"
  }
}

# ---------------------------------------------------------------- contas reais

function Get-ContasReais {
  $saida = New-Object System.Collections.Generic.List[object]
  $base = Open-Base ([Microsoft.Win32.RegistryHive]::LocalMachine)
  try {
    $pl = $base.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList', $false)
    if (-not $pl) { return @() }
    try {
      foreach ($sid in $pl.GetSubKeyNames()) {
        if ($sid -notmatch '^S-1-(5-21|12-1)-[\d-]+$') { continue }
        $sk = $pl.OpenSubKey($sid, $false)
        if (-not $sk) { continue }
        try {
          $pasta = [string]$sk.GetValue('ProfileImagePath', '')
          if (-not $pasta -or -not [IO.Directory]::Exists($pasta)) { continue }
          $nome = '?'
          try {
            $secId = New-Object System.Security.Principal.SecurityIdentifier($sid)
            $nome = $secId.Translate([System.Security.Principal.NTAccount]).Value
          } catch { }
          $saida.Add([pscustomobject]@{
              SID   = $sid
              Pasta = $pasta
              Nome  = $nome
            })
        } finally { $sk.Dispose() }
      }
    } finally { $pl.Dispose() }
  } finally { $base.Dispose() }
  return @($saida.ToArray())
}

function Measure-PacoteNaPasta([Parameter(Mandatory)][string]$PastaPacote) {
  if (-not [IO.Directory]::Exists($PastaPacote)) {
    return [pscustomobject]@{ Estado = 'ausente'; Arquivos = 0; MaisNovo = $null; Truncado = $false }
  }
  $teto = 200000
  $vistas = 0
  $contagem = 0
  $maisNovo = [datetime]::MinValue
  $pilha = New-Object System.Collections.Generic.Stack[string]
  $pilha.Push($PastaPacote)
  $truncado = $false

  while ($pilha.Count -gt 0) {
    $dir = $pilha.Pop()
    try {
      foreach ($arq in [IO.Directory]::EnumerateFiles($dir)) {
        $vistas++
        if ($vistas -gt $teto) { $truncado = $true; break }
        $contagem++
        try {
          $dt = [IO.File]::GetLastWriteTime($arq)
          if ($dt -gt $maisNovo) { $maisNovo = $dt }
        } catch { }
      }
      if ($truncado) { break }
      foreach ($sub in [IO.Directory]::EnumerateDirectories($dir)) {
        $vistas++
        if ($vistas -gt $teto) { $truncado = $true; break }
        $nomeSub = [IO.Path]::GetFileName($sub)
        if ($nomeSub -ieq 'AC' -or $nomeSub -ieq 'SystemAppData') { continue }
        $pilha.Push($sub)
      }
      if ($truncado) { break }
    } catch [System.UnauthorizedAccessException] {
      if ($dir -eq $PastaPacote) {
        return [pscustomobject]@{ Estado = 'sem acesso'; Arquivos = 0; MaisNovo = $null; Truncado = $false }
      }
    } catch { }
  }

  $estado = if ($contagem -le 4) { 'nunca aberto' } else { 'usado' }
  return [pscustomobject]@{
    Estado   = $estado
    Arquivos = $contagem
    MaisNovo = $(if ($maisNovo -gt [datetime]::MinValue) { $maisNovo } else { $null })
    Truncado = $truncado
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
  Remove-RegistroAjuste, New-ChaveAjuste, Remove-ChaveAjuste, Set-ServicoAjuste, Set-TarefaAjuste,
  Get-Ajustes, Test-Ajustes, Undo-Ajuste, New-PontoRestauracao, Test-Admin, Read-ValorRegistro,
  Remove-ArquivosDiretos, Test-FamiliaPacote, Resolve-NomesExtras, Get-EstadoExtras, Invoke-Extras,
  Get-PcGerenciado, Test-PoliticaGerenciada, Get-ContasReais, Measure-PacoteNaPasta,
  Test-InteropBusca, Get-EscopoBuscaIncluido, Get-RegrasUsuarioBusca, Set-EscopoBuscaCom, Remove-EscopoBuscaCom, Restore-EscopoBusca, Set-EscopoBuscaAjuste
