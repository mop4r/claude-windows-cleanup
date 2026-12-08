# Testes do checar_drivers.ps1 que nao usam rede: o script recusa configuracao ruim e sai calado
# (codigo 0) em vez de travar a abertura da sessao. Rodar: Invoke-Pester -Path scripts/testes
$script:Ps1 = Join-Path (Split-Path $PSScriptRoot -Parent) 'checar_drivers.ps1'

function Invoke-Checar([string]$Json, [switch]$SemTexto, [switch]$SemArquivo) {
  $dir = Join-Path ([IO.Path]::GetTempPath()) ("checar-drivers-" + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $dir | Out-Null
  try {
    $cfg = Join-Path $dir 'drivers.json'
    if (-not $SemArquivo) { [IO.File]::WriteAllText($cfg, $Json) }
    $argumentos = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $script:Ps1, '-Forcar', '-Config', $cfg)
    if (-not $SemTexto) { $argumentos += '-Texto' }
    $saida = & powershell.exe @argumentos 2>&1
    return [pscustomobject]@{ Codigo = $LASTEXITCODE; Saida = ($saida -join "`n") }
  } finally { Remove-Item -LiteralPath $dir -Recurse -Force }
}

$placaDaqui = (Get-CimInstance Win32_BaseBoard).Product

Describe 'checar_drivers.ps1: configuracao' {
  It 'sem drivers.json sai 0 e explica' {
    $r = Invoke-Checar -SemArquivo
    $r.Codigo | Should Be 0
    $r.Saida | Should Match 'sem configuracao'
  }
  It 'sem drivers.json e sem -Texto nao imprime nada (hook calado)' {
    $r = Invoke-Checar -SemArquivo -SemTexto
    $r.Codigo | Should Be 0
    $r.Saida | Should BeNullOrEmpty
  }
  It 'arquivo vazio sai 0 com motivo' {
    $r = Invoke-Checar ''
    $r.Codigo | Should Be 0
    $r.Saida | Should Match 'vazio'
  }
  It 'JSON quebrado sai 0 com motivo' {
    $r = Invoke-Checar '{ "placa": '
    $r.Codigo | Should Be 0
    $r.Saida | Should Match 'invalido'
  }
  It 'recusa apiUrl fora do dominio da ASUS' {
    $r = Invoke-Checar ('{ "placa": "X", "asus": { "apiUrl": "https://asus.com.exemplo.net/api", "itens": [] } }')
    $r.Saida | Should Match 'asus.apiUrl'
  }
  It 'recusa apiUrl em http' {
    $r = Invoke-Checar ('{ "placa": "X", "asus": { "apiUrl": "http://www.asus.com/api", "itens": [] } }')
    $r.Saida | Should Match 'asus.apiUrl'
  }
  It 'recusa item da ASUS sem campos' {
    $r = Invoke-Checar ('{ "placa": "X", "asus": { "apiUrl": "https://www.asus.com/api", "itens": [ { "nome": "a" } ] } }')
    $r.Saida | Should Match 'cada item'
  }
  It 'recusa secao amd sem padrao' {
    $r = Invoke-Checar ('{ "placa": "X", "amd": { "pagina": "https://www.amd.com/x.html" } }')
    $r.Saida | Should Match 'amd.pagina'
  }
  It 'recusa diasEntreChecagens fora da faixa' {
    $r = Invoke-Checar ('{ "placa": "X", "diasEntreChecagens": 0 }')
    $r.Saida | Should Match 'diasEntreChecagens'
  }
  It 'placa diferente sai 0 sem consultar nada' {
    $r = Invoke-Checar ('{ "placa": "PLACA-QUE-NAO-EXISTE", "amd": { "pagina": "https://www.amd.com/x.html", "padraoArquivo": "a-([0-9.]+)\\.exe" } }')
    $r.Codigo | Should Be 0
    $r.Saida | Should Match 'diferente da configurada'
  }
  It 'o exemplo do repositorio e uma configuracao valida' {
    $exemplo = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'drivers.exemplo.json'
    $json = [IO.File]::ReadAllText($exemplo) -replace '"placa": "[^"]*"', '"placa": "PLACA-QUE-NAO-EXISTE"'
    $r = Invoke-Checar $json
    $r.Saida | Should Match 'diferente da configurada'
  }
}
