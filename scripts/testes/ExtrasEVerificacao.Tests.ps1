# Testes das novas funcoes de Ajustes.psm1 e dos catalogos reais (Pester 3.4).
$scriptsDir = Split-Path $PSScriptRoot -Parent
$modulo = Join-Path $scriptsDir 'lib\Ajustes.psm1'
Import-Module $modulo -Force

$sufixo = '{0:x8}' -f (Get-Random)
$chaveBase = "HKCU:\Software\limpeza-windows-teste-ex-$sufixo"

Describe 'Novas operacoes de registro e verificacao' {
  Set-ArquivoAjustes (Join-Path $TestDrive 'ajustes-novos.jsonl')

  try {
    It 'Remove-RegistroAjuste apaga, Test-Ajustes diz aplicado, desfaz volta igual e ausente da ja' {
      New-Item $chaveBase -Force | Out-Null
      New-ItemProperty $chaveBase -Name Rem -Value 42 -PropertyType DWord | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste remove registro'
      (Remove-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome 'Rem') | Should Match '^ok'
      (Read-ValorRegistro $chaveBase 'Rem').Existe | Should Be $false
      (Remove-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome 'Rem') | Should Match '^ja'
      $ver = @(Test-Ajustes -Lote $lote)
      $ver.Count | Should Be 1
      $ver[0].Situacao | Should Be 'aplicado'
      (Undo-Ajuste -Lote $lote) | Should Match '^voltou'
      (Get-ItemProperty $chaveBase).Rem | Should Be 42
      Remove-Item $chaveBase -Recurse -Force
    }

    It 'New-ChaveAjuste cria chave e desfazer apaga so a criada mantendo a pai' {
      New-Item $chaveBase -Force | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste nova chave'
      (New-ChaveAjuste -Lote $lote -Chave "$chaveBase\filha\neta") | Should Match '^ok'
      Test-Path "$chaveBase\filha\neta" | Should Be $true
      (New-ChaveAjuste -Lote $lote -Chave "$chaveBase\filha\neta") | Should Match '^ja'
      (Undo-Ajuste -Lote $lote) | Should Match '^voltou'
      Test-Path "$chaveBase\filha" | Should Be $false
      Test-Path $chaveBase | Should Be $true
      Remove-Item $chaveBase -Recurse -Force
    }

    It 'Remove-ChaveAjuste guarda valores de tipos diferentes, desfaz recria e recusa com subchave' {
      New-Item "$chaveBase\alvo" -Force | Out-Null
      New-ItemProperty "$chaveBase\alvo" -Name D -Value 10 -PropertyType DWord | Out-Null
      New-ItemProperty "$chaveBase\alvo" -Name S -Value 'abc' -PropertyType String | Out-Null
      New-ItemProperty "$chaveBase\alvo" -Name B -Value ([byte[]](1, 2, 3)) -PropertyType Binary | Out-Null
      New-ItemProperty "$chaveBase\alvo" -Name M -Value ([string[]]('x', 'y')) -PropertyType MultiString | Out-Null

      $lote = New-LoteAjuste -Descricao 'teste remove chave'
      (Remove-ChaveAjuste -Lote $lote -Chave "$chaveBase\alvo") | Should Match '^ok'
      Test-Path "$chaveBase\alvo" | Should Be $false
      (Undo-Ajuste -Lote $lote) | Should Match '^voltou'
      $k = Get-Item "$chaveBase\alvo"
      $k.GetValue('D') | Should Be 10
      $k.GetValue('S') | Should Be 'abc'
      ($k.GetValue('B') -join ',') | Should Be '1,2,3'
      ($k.GetValue('M') -join ',') | Should Be 'x,y'

      New-Item "$chaveBase\alvo\sub" -Force | Out-Null
      (Remove-ChaveAjuste -Lote $lote -Chave "$chaveBase\alvo") | Should Match '^FALHOU'
      Test-Path "$chaveBase\alvo\sub" | Should Be $true
      Remove-Item $chaveBase -Recurse -Force
    }

    It 'Remove-ChaveAjuste de chave vazia: verificar diz aplicado e revertido, e desfazer recria' {
      New-Item "$chaveBase\vazia" -Force | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste chave vazia'
      (Remove-ChaveAjuste -Lote $lote -Chave "$chaveBase\vazia") | Should Match '^ok'
      (@(Test-Ajustes -Lote $lote)[0]).Situacao | Should Be 'aplicado'
      New-Item "$chaveBase\vazia" -Force | Out-Null
      (@(Test-Ajustes -Lote $lote)[0]).Situacao | Should Be 'revertido'
      Remove-Item "$chaveBase\vazia" -Force
      (Undo-Ajuste -Lote $lote) | Should Match '^voltou'
      Test-Path "$chaveBase\vazia" | Should Be $true
      Remove-Item $chaveBase -Recurse -Force
    }

    It 'Test-Ajustes distingue aplicado, revertido e mudou' {
      New-Item $chaveBase -Force | Out-Null
      New-ItemProperty $chaveBase -Name V -Value 1 -PropertyType DWord | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste verificar'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome 'V' -Valor 2 | Out-Null
      (@(Test-Ajustes -Lote $lote)[0]).Situacao | Should Be 'aplicado'
      Set-ItemProperty $chaveBase -Name 'V' -Value 1
      (@(Test-Ajustes -Lote $lote)[0]).Situacao | Should Be 'revertido'
      Set-ItemProperty $chaveBase -Name 'V' -Value 99
      (@(Test-Ajustes -Lote $lote)[0]).Situacao | Should Be 'mudou'
      Undo-Ajuste -Lote $lote -Forcar | Out-Null
      Remove-Item $chaveBase -Recurse -Force
    }
  } finally {
    if (Test-Path $chaveBase) { Remove-Item $chaveBase -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

Describe 'Motor de extras' {
  Set-ArquivoAjustes (Join-Path $TestDrive 'ajustes-extras.jsonl')
  $catTeste = [ordered]@{
    Um = @{
      Condicao = { $true }; Motivo = ''
      Itens = @(
        @{ K = "$chaveBase\e1"; N = 'A'; V = 1 }
        @{ K = "$chaveBase\e1"; N = 'B'; V = 2 }
      )
    }
    Condicional = @{
      Condicao = { $true }; Motivo = ''
      Itens = @(
        @{ K = "$chaveBase\naoExiste"; N = 'X'; V = 1; SoSeExistir = $true }
        @{ K = "$chaveBase\alvo2"; N = 'Y'; V = 1; SoSeExistirChave = "$chaveBase\depNaoExiste" }
      )
    }
  }

  try {
    It 'Simular nao grava nada nem escreve no journal' {
      $linhasAntes = @(Get-Content (Get-ArquivoAjustes) -ErrorAction SilentlyContinue).Count
      $sim = @(Invoke-Extras -Catalogo $catTeste -Nomes @('Um') -Simular)
      ($sim -join "`n") | Should Match 'mudaria'
      Test-Path "$chaveBase\e1" | Should Be $false
      @(Get-Content (Get-ArquivoAjustes) -ErrorAction SilentlyContinue).Count | Should Be $linhasAntes
    }

    It 'Get-EstadoExtras e Invoke-Extras aplicam, pulam SoSeExistir/SoSeExistirChave e reportam parcial/aplicado' {
      $est0 = @(Get-EstadoExtras -Catalogo $catTeste)
      ($est0 | Where-Object { $_ -like 'Um*' }) | Should Match 'nao aplicado'
      ($est0 | Where-Object { $_ -like 'Condicional*' }) | Should Match 'nada neste PC'

      $lote = New-LoteAjuste -Descricao 'teste extras'
      Set-RegistroAjuste -Lote $lote -Chave "$chaveBase\e1" -Nome 'A' -Valor 1 | Out-Null
      $est1 = @(Get-EstadoExtras -Catalogo $catTeste)
      ($est1 | Where-Object { $_ -like 'Um*' }) | Should Match 'parcial \(1 de 2\)'

      Invoke-Extras -Lote $lote -Catalogo $catTeste -Nomes @('Um', 'Condicional') | Out-Null
      $est2 = @(Get-EstadoExtras -Catalogo $catTeste)
      ($est2 | Where-Object { $_ -like 'Um*' }) | Should Match 'aplicado'
      Test-Path "$chaveBase\naoExiste" | Should Be $false
      Test-Path "$chaveBase\alvo2" | Should Be $false

      Undo-Ajuste -Lote $lote | Out-Null
    }
  } finally {
    if (Test-Path $chaveBase) { Remove-Item $chaveBase -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

Describe 'Remove-ArquivosDiretos e Test-FamiliaPacote' {
  It 'apaga so os que casam no nivel da pasta e recusa juncao' {
    $alvo = Join-Path $TestDrive 'alvo-logs'
    $sub = Join-Path $alvo 'sub'
    New-Item $sub -ItemType Directory -Force | Out-Null
    Set-Content (Join-Path $alvo 'DiagTrack1.etl') 'a' -Encoding ASCII
    Set-Content (Join-Path $alvo 'Outro.etl') 'b' -Encoding ASCII
    Set-Content (Join-Path $sub 'DiagTrack2.etl') 'c' -Encoding ASCII

    $res = @(Remove-ArquivosDiretos -Pasta $alvo -Padrao 'DiagTrack*')
    Test-Path (Join-Path $alvo 'DiagTrack1.etl') | Should Be $false
    Test-Path (Join-Path $alvo 'Outro.etl') | Should Be $true
    Test-Path (Join-Path $sub 'DiagTrack2.etl') | Should Be $true
    ($res -join "`n") | Should Match 'total   1 arquivo'

    $juncao = Join-Path $TestDrive 'juncao-logs'
    cmd /c mklink /J "`"$juncao`"" "`"$alvo`"" | Out-Null
    Set-Content (Join-Path $alvo 'DiagTrack3.etl') 'd' -Encoding ASCII
    $rj = @(Remove-ArquivosDiretos -Pasta $juncao -Padrao 'DiagTrack*')
    ($rj -join "`n") | Should Match '^FALHOU'
    Test-Path (Join-Path $alvo 'DiagTrack3.etl') | Should Be $true
    cmd /c rmdir "`"$juncao`"" | Out-Null
  }

  It 'Test-FamiliaPacote valida formato esperado' {
    Test-FamiliaPacote 'Microsoft.BingWeather_8wekyb3d8bbwe' | Should Be $true
    Test-FamiliaPacote '' | Should Be $false
    Test-FamiliaPacote '..\x_8wekyb3d8bbwe' | Should Be $false
    Test-FamiliaPacote 'Microsoft.BingWeather' | Should Be $false
    Test-FamiliaPacote 'Microsoft.BingWeather_8WEKYB3D8BBWE' | Should Be $false
    Test-FamiliaPacote 'Microsoft Bing_8wekyb3d8bbwe' | Should Be $false
  }
}

Describe 'Catalogos reais de telemetria.ps1 e ajustes.ps1' {
  $tiposValidos = @('String', 'ExpandString', 'DWord', 'QWord', 'Binary', 'MultiString')
  $pares = @(
    @{ Nome = 'telemetria.ps1'; Cat = (Join-Path $scriptsDir 'lib\CatalogoTelemetria.ps1'); Script = (Join-Path $scriptsDir 'telemetria.ps1') }
    @{ Nome = 'ajustes.ps1'; Cat = (Join-Path $scriptsDir 'lib\CatalogoAjustes.ps1'); Script = (Join-Path $scriptsDir 'ajustes.ps1') }
  )

  foreach ($p in $pares) {
    It "$($p.Nome): itens tem K, N, T validos" {
      $cat = & $p.Cat
      foreach ($k in $cat.Keys) {
        foreach ($it in $cat[$k].Itens) {
          $it.K | Should Match '^(HKLM|HKCU):\\'
          $op = if ($it.Op) { $it.Op } else { 'Valor' }
          if ($op -notin 'CriarChave', 'ApagarChave') {
            [string]::IsNullOrWhiteSpace($it.N) | Should Be $false
          }
          if ($it.T) {
            ($tiposValidos -contains $it.T) | Should Be $true
          }
        }
      }
    }

    It "$($p.Nome): chamado por powershell -File, aceita -Extras A,B (chega como um texto so) e recusa nome errado" {
      $cat = & $p.Cat
      $dois = @($cat.Keys)[0..1]
      $saida = @(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $p.Script -Simular -Extras ($dois -join ',') 2>&1)
      $LASTEXITCODE | Should Be 0
      ($saida -join "`n") | Should Match ("== Extra: " + [regex]::Escape($dois[0]))
      ($saida -join "`n") | Should Match ("== Extra: " + [regex]::Escape($dois[1]))
      $ruim = @(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $p.Script -Simular -Extras 'NaoExiste' 2>&1)
      $LASTEXITCODE | Should Be 1
      ($ruim -join "`n") | Should Match 'extra desconhecido: NaoExiste'
    }
  }
}

Describe 'Resolve-NomesExtras' {
  $cat = [ordered]@{ Um = @{}; Dois = @{} }
  It 'aceita lista, texto com virgulas e repeticao, e recusa nome fora do catalogo' {
    (Resolve-NomesExtras -Catalogo $cat -Nomes @('Um', 'Dois')) -join ',' | Should Be 'Um,Dois'
    (Resolve-NomesExtras -Catalogo $cat -Nomes @('Um, Dois')) -join ',' | Should Be 'Um,Dois'
    (Resolve-NomesExtras -Catalogo $cat -Nomes @('Um,Um')) -join ',' | Should Be 'Um'
    @(Resolve-NomesExtras -Catalogo $cat -Nomes @()).Count | Should Be 0
    { Resolve-NomesExtras -Catalogo $cat -Nomes @('Tres') } | Should Throw 'extra desconhecido'
  }
}
