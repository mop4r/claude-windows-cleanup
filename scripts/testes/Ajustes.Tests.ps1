# Testes do modulo Ajustes (Pester 3.4, que vem no Windows).
# Rodar: powershell -NoProfile -Command "Invoke-Pester -Path <esta pasta>"
# Mexe so numa chave propria em HKCU e numa tarefa agendada propria (apagadas no fim).
$modulo = Join-Path (Split-Path $PSScriptRoot -Parent) 'lib\Ajustes.psm1'
Import-Module $modulo -Force

$sufixo = '{0:x8}' -f (Get-Random)
$chaveBase = "HKCU:\Software\limpeza-windows-teste-$sufixo"
$pastaTarefa = "\limpeza-windows-teste-$sufixo\"

function Get-LinhasArquivo { @(Get-Content -LiteralPath (Get-ArquivoAjustes) -Encoding UTF8 | Where-Object { $_ }) }

Describe 'Ajustes de registro com desfazer' {
  Set-ArquivoAjustes (Join-Path $TestDrive 'ajustes.jsonl')

  try {
    It 'cria valor em chave nova e o desfazer apaga o valor e as chaves criadas' {
      $lote = New-LoteAjuste -Descricao 'teste chave nova'
      $r = Set-RegistroAjuste -Lote $lote -Chave "$chaveBase\a\b" -Nome 'Novo' -Valor 7
      $r | Should Match '^ok'
      (Get-ItemProperty "$chaveBase\a\b").Novo | Should Be 7
      $u = @(Undo-Ajuste -Lote $lote)
      $u[0] | Should Match '^voltou'
      Test-Path $chaveBase | Should Be $false
    }

    It 'repetir o mesmo ajuste nao grava segundo item' {
      $lote = New-LoteAjuste -Descricao 'teste idempotente'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome 'X' -Valor 1 | Out-Null
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome 'X' -Valor 1 | Should Match '^ja'
      @(Get-Ajustes -Lote $lote).Count | Should Be 1
      Undo-Ajuste -Lote $lote | Out-Null
    }

    It 'volta valor anterior de cada tipo, sem perder nada' {
      New-Item $chaveBase -Force | Out-Null
      New-ItemProperty $chaveBase -Name S -Value 'antes %TEMP%' -PropertyType ExpandString | Out-Null
      New-ItemProperty $chaveBase -Name D -Value 4294967295 -PropertyType DWord | Out-Null
      New-ItemProperty $chaveBase -Name Q -Value ([long]-2) -PropertyType QWord | Out-Null
      New-ItemProperty $chaveBase -Name B -Value ([byte[]](3, 0, 0, 0, 255)) -PropertyType Binary | Out-Null
      New-ItemProperty $chaveBase -Name M -Value ([string[]]('um', 'dois')) -PropertyType MultiString | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste tipos'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome S -Valor 'depois' -Tipo String | Should Match '^ok'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome D -Valor 0 | Should Match '^ok'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome Q -Valor 5 -Tipo QWord | Should Match '^ok'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome B -Valor ([byte[]](2, 0, 0, 0)) -Tipo Binary | Should Match '^ok'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome M -Valor ([string[]]('tres')) -Tipo MultiString | Should Match '^ok'
      @(Undo-Ajuste -Lote $lote | Where-Object { $_ -notmatch '^voltou' }).Count | Should Be 0

      $k = Get-Item $chaveBase
      $k.GetValueKind('S') | Should Be 'ExpandString'
      $k.GetValue('S', $null, 'DoNotExpandEnvironmentNames') | Should Be 'antes %TEMP%'
      $k.GetValue('D') | Should Be -1      # 0xFFFFFFFF lido como Int32
      $k.GetValue('Q') | Should Be -2
      ($k.GetValue('B') -join ',') | Should Be '3,0,0,0,255'
      ($k.GetValue('M') -join ',') | Should Be 'um,dois'
      Remove-Item $chaveBase -Recurse -Force
    }

    It 'nao volta valor que mudou depois, a nao ser com -Forcar' {
      $lote = New-LoteAjuste -Descricao 'teste mudou'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome V -Valor 1 | Out-Null
      Set-ItemProperty $chaveBase -Name V -Value 99
      (Undo-Ajuste -Lote $lote) | Should Match '^MUDOU'
      (Get-ItemProperty $chaveBase).V | Should Be 99
      (Undo-Ajuste -Lote $lote -Forcar) | Should Match '^voltou'
      Test-Path $chaveBase | Should Be $false
      Undo-Ajuste -Lote $lote | Should Be 'nada a desfazer'
    }

    It 'desfaz um item so pelo id' {
      $lote = New-LoteAjuste -Descricao 'teste por id'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome P1 -Valor 1 | Out-Null
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome P2 -Valor 2 | Out-Null
      $id2 = (@(Get-Ajustes -Lote $lote) | Where-Object { $_.Alvo -like '*\P2' }).Id
      (Undo-Ajuste -Id $id2) | Should Match '^voltou'
      $p = Get-ItemProperty $chaveBase
      $p.P1 | Should Be 1
      ($p.PSObject.Properties.Name -contains 'P2') | Should Be $false
      Undo-Ajuste -Ultimo | Out-Null
      Test-Path $chaveBase | Should Be $false
    }

    It 'linha estragada no arquivo e ignorada com aviso' {
      Add-Content -LiteralPath (Get-ArquivoAjustes) -Value '{isto nao e json' -Encoding UTF8
      { Get-Ajustes -WarningAction SilentlyContinue } | Should Not Throw
      @(Get-Ajustes -WarningAction SilentlyContinue).Count | Should BeGreaterThan 0
    }

    It 'recusa chave fora de HKLM/HKCU e lote mal formado' {
      $lote = New-LoteAjuste -Descricao 'teste recusa'
      Set-RegistroAjuste -Lote $lote -Chave 'HKU:\x' -Nome a -Valor 1 | Should Match '^FALHOU'
      Set-RegistroAjuste -Lote $lote -Chave 'HKCU:\Software\..\x' -Nome a -Valor 1 | Should Match '^FALHOU'
      { Set-RegistroAjuste -Lote 'abc' -Chave $chaveBase -Nome a -Valor 1 } | Should Throw
    }

    It 'grava o item antes de mudar (sobrevive a queda no meio)' {
      $lote = New-LoteAjuste -Descricao 'teste ordem'
      Set-RegistroAjuste -Lote $lote -Chave $chaveBase -Nome O -Valor 3 | Out-Null
      $item = (Get-LinhasArquivo | Select-Object -Last 1) | ConvertFrom-Json
      $item.tipo | Should Be 'registro'
      $item.existia | Should Be $false
      Undo-Ajuste -Lote $lote | Out-Null
    }

    It 'desabilita e volta tarefa agendada' {
      $acao = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c exit 0'
      Register-ScheduledTask -TaskPath $pastaTarefa -TaskName 'tarefa' -Action $acao | Out-Null
      $lote = New-LoteAjuste -Descricao 'teste tarefa'
      Set-TarefaAjuste -Lote $lote -Caminho $pastaTarefa -Nome 'tarefa' -Habilitada $false | Should Match '^ok'
      (Get-ScheduledTask -TaskPath $pastaTarefa -TaskName 'tarefa').State | Should Be 'Disabled'
      Set-TarefaAjuste -Lote $lote -Caminho $pastaTarefa -Nome 'tarefa' -Habilitada $false | Should Match '^ja'
      (Undo-Ajuste -Lote $lote) | Should Match '^voltou'
      (Get-ScheduledTask -TaskPath $pastaTarefa -TaskName 'tarefa').State | Should Not Be 'Disabled'
    }
  } finally {
    if (Test-Path $chaveBase) { Remove-Item $chaveBase -Recurse -Force }
    Get-ScheduledTask -TaskPath $pastaTarefa -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false
    $svc = New-Object -ComObject Schedule.Service; $svc.Connect()
    try { $svc.GetFolder('\').DeleteFolder($pastaTarefa.Trim('\'), 0) } catch { }
  }
}

Describe 'Nome de servico' {
  Set-ArquivoAjustes (Join-Path $TestDrive 'ajustes-servico.jsonl')
  $lote = New-LoteAjuste -Descricao 'teste nome de servico'
  $inexistente = "Servico Com Espaco Teste $sufixo"

  It 'aceita nome com espaco (ex.: Apple Mobile Device Service)' {
    Set-ServicoAjuste -Lote $lote -Nome $inexistente -Inicio Manual | Should Match '^nao ha'
  }

  foreach ($ruim in @('..\Tcpip', 'a\b', 'svc*', 'svc?', 'svc[1]', ' inicio', 'fim ', 'dois  espacos', '')) {
    It "recusa nome '$ruim'" {
      { Set-ServicoAjuste -Lote $lote -Nome $ruim -Inicio Manual } | Should Throw
    }
  }

  It 'nome recusado nao grava nada no registro de ajustes' {
    @(Get-Ajustes -Lote $lote).Count | Should Be 0
  }
}
