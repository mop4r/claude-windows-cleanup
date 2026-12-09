$raizRepo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Import-Module (Join-Path $raizRepo 'scripts\lib\Ajustes.psm1') -Force

Describe 'PC gerenciado' {
  It 'Get-PcGerenciado devolve objeto com Gerenciado booleano e Motivos' {
    $r = Get-PcGerenciado
    ($r.Gerenciado -is [bool]) | Should Be $true
    $null -ne $r.Motivos | Should Be $true
  }

  It 'Test-PoliticaGerenciada pula HKLM\SOFTWARE\Policies\* quando gerenciado e nao MesmoGerenciado' {
    (Test-PoliticaGerenciada -Chave 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -PcGerenciado $true -MesmoGerenciado $false) | Should Be $true
    (Test-PoliticaGerenciada -Chave 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -PcGerenciado $true -MesmoGerenciado $true) | Should Be $false
    (Test-PoliticaGerenciada -Chave 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -PcGerenciado $false -MesmoGerenciado $false) | Should Be $false
    (Test-PoliticaGerenciada -Chave 'HKCU:\Software\Policies\Microsoft\Edge' -PcGerenciado $true -MesmoGerenciado $false) | Should Be $false
  }

  It 'Invoke-Extras pula HKLM\Policies com -PularPoliticasHklm e simula sem ele' {
    $cat = @{
      Teste = @{
        Condicao = { $true }
        Motivo   = ''
        Itens    = @(
          @{ K = 'HKLM:\SOFTWARE\Policies\Microsoft\Teste'; N = 'V'; V = 1 }
          @{ K = 'HKCU:\Software\Teste'; N = 'V'; V = 1 }
        )
      }
    }
    $comPulo = @(Invoke-Extras -Catalogo $cat -Nomes @('Teste') -Simular -PularPoliticasHklm)
    ($comPulo -join "`n") | Should Match 'pulado\s+HKLM:\\SOFTWARE\\Policies\\Microsoft\\Teste\\V \(PC gerenciado\)'
    ($comPulo -join "`n") | Should Match 'HKCU:\\Software\\Teste\\V'

    $semPulo = @(Invoke-Extras -Catalogo $cat -Nomes @('Teste') -Simular)
    ($semPulo -join "`n") | Should Not Match '\(PC gerenciado\)'
  }
}

Describe 'Contas reais e medicao de pacote' {
  It 'Get-ContasReais inclui a conta atual e nenhum SID fora do padrao' {
    $atualSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $contas = @(Get-ContasReais)
    $contas.Count | Should BeGreaterThan 0
    ($contas.SID -contains $atualSid) | Should Be $true
    foreach ($c in $contas) {
      $c.SID | Should Match '^S-1-(5-21|12-1)-[\d-]+$'
    }
  }

  It 'Measure-PacoteNaPasta ignora AC e SystemAppData e marca <= 4 como nunca aberto' {
    $pkg = Join-Path $TestDrive 'PkgTeste'
    $ac = Join-Path $pkg 'AC\Temp'
    $sys = Join-Path $pkg 'SystemAppData\Helium'
    $dados = Join-Path $pkg 'LocalState'
    New-Item -ItemType Directory -Path $ac, $sys, $dados -Force | Out-Null

    1..10 | ForEach-Object {
      [IO.File]::WriteAllText((Join-Path $ac "a$_.txt"), 'x')
      [IO.File]::WriteAllText((Join-Path $sys "s$_.txt"), 'x')
    }
    1..4 | ForEach-Object {
      [IO.File]::WriteAllText((Join-Path $dados "d$_.txt"), 'x')
    }

    $m1 = Measure-PacoteNaPasta -PastaPacote $pkg
    $m1.Estado | Should Be 'nunca aberto'
    $m1.Arquivos | Should Be 4

    [IO.File]::WriteAllText((Join-Path $dados 'd5.txt'), 'x')
    $m2 = Measure-PacoteNaPasta -PastaPacote $pkg
    $m2.Estado | Should Be 'usado'
    $m2.Arquivos | Should Be 5
  }
}

Describe 'indice-busca.ps1 validacao e lista' {
  It 'recusa caminho relativo, inexistente, com .. e juncao' {
    $script = Join-Path $raizRepo 'scripts\indice-busca.ps1'

    $outRel = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Excluir 'pasta\relativa' -Simular 2>&1
    $LASTEXITCODE | Should Be 1
    ($outRel -join "`n") | Should Match 'FALHOU'

    $outInex = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Excluir (Join-Path $TestDrive 'nao-existe-xyz') -Simular 2>&1
    $LASTEXITCODE | Should Be 1
    ($outInex -join "`n") | Should Match 'FALHOU'

    $outDot = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Excluir 'C:\Windows\..\Users' -Simular 2>&1
    $LASTEXITCODE | Should Be 1
    ($outDot -join "`n") | Should Match 'FALHOU'

    $alvo = Join-Path $TestDrive 'AlvoJuncao'
    $juncao = Join-Path $TestDrive 'MinhaJuncao'
    New-Item -ItemType Directory -Path $alvo -Force | Out-Null
    & "$env:SystemRoot\System32\cmd.exe" /c "mklink /J `"$juncao`" `"$alvo`"" | Out-Null
    $outJunc = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Excluir $juncao -Simular 2>&1
    $LASTEXITCODE | Should Be 1
    ($outJunc -join "`n") | Should Match 'reparse point|FALHOU'
  }

  It 'aceita lista com virgula por powershell -File -Simular' {
    $script = Join-Path $raizRepo 'scripts\indice-busca.ps1'
    $p1 = Join-Path $TestDrive 'PastaUm'
    $p2 = Join-Path $TestDrive 'PastaDois'
    New-Item -ItemType Directory -Path $p1, $p2 -Force | Out-Null
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Excluir "$p1,$p2" -Simular 2>&1
    # Pode sair 0 (simulacao) ou 1 (se interop falhar neste PC), mas nao deve falhar na validacao de caminho
    ($out -join "`n") | Should Not Match 'caminho nao pode|pasta nao existe|reparse point'
  }
}

Describe 'Escopo de busca no journal' {
  It 'registra, consulta assinaturas e desfaz escopoBusca com COM falso injetado' {
    $jsonl = Join-Path $TestDrive 'ajustes-escopo.jsonl'
    Set-ArquivoAjustes -Caminho $jsonl

    $arqEstado = Join-Path $TestDrive 'estado-escopo.txt'
    [IO.File]::WriteAllText($arqEstado, 'True')
    Mock -ModuleName Ajustes Test-InteropBusca { $true }
    Mock -ModuleName Ajustes Get-EscopoBuscaIncluido { ([IO.File]::ReadAllText($arqEstado) -eq 'True') }.GetNewClosure()
    Mock -ModuleName Ajustes Get-RegrasUsuarioBusca { @() }
    Mock -ModuleName Ajustes Set-EscopoBuscaCom { param($Url, $Incluir) [IO.File]::WriteAllText($arqEstado, "$Incluir") }.GetNewClosure()
    Mock -ModuleName Ajustes Remove-EscopoBuscaCom { param($Url) [IO.File]::WriteAllText($arqEstado, 'True') }.GetNewClosure()

    $lote = New-LoteAjuste -Descricao 'teste escopo' -PontoRestauracao $null
    $res = Set-EscopoBuscaAjuste -Lote $lote -Url 'file:///C:\Dados\Teste\' -Incluir $false
    $res | Should Match '^ok\s+escopo'
    [IO.File]::ReadAllText($arqEstado) | Should Be 'False'

    $itens = @(Get-Ajustes -Lote $lote)
    $itens.Count | Should Be 1
    $itens[0].Situacao | Should Be 'aplicado'
    $itens[0].Alvo | Should Be 'escopo file:///C:\Dados\Teste\'

    $desf = @(Undo-Ajuste -Lote $lote)
    ($desf -join "`n") | Should Match '^voltou\s+escopo'
    [IO.File]::ReadAllText($arqEstado) | Should Be 'True'
  }
}

Describe 'Ordem da vtable do indice de busca (licoes R25)' {
  It 'ISearchCrawlScopeManager declarado na ordem oficial ate o ultimo metodo' {
    $fonte = [IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'lib\Ajustes.psm1'))
    $bloco = [regex]::Match($fonte, 'interface ISearchCrawlScopeManager \{(?<c>[^}]*)\}').Groups['c'].Value
    $nomes = @([regex]::Matches($bloco, 'void (\w+)\(') | ForEach-Object { $_.Groups[1].Value })
    ($nomes -join ',') | Should Be ('AddDefaultScopeRule,AddRoot,RemoveRoot,EnumerateRoots,AddHierarchicalScope,AddUserScopeRule,' +
      'RemoveScopeRule,EnumerateScopeRules,HasParentScopeRule,HasChildScopeRule,IncludedInCrawlScope,IncludedInCrawlScopeEx,' +
      'RevertToDefaultScopes,SaveAll,GetParentScopeVersionId,RemoveDefaultScopeRule')
  }
}
