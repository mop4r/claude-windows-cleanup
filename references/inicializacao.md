# Inicialização e serviços

## Desligar sem desinstalar (resiste a atualização do app)
- **Entrada em `Run` (HKCU/HKLM):** não apagar; marcar como desabilitada, como faz o Gerenciador de Tarefas: em
  `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run`, um valor binário com o mesmo nome =
  `03 00 00 00` + FILETIME (8 bytes). Para a HKLM, usar a chave `StartupApproved\Run` da HKLM.
- **Atalho na pasta Inicializar:** `StartupApproved\StartupFolder` (HKCU para a pasta do usuário, HKLM para a
  "Common Startup"), valor = nome do `.lnk`.
- **App da Store com startupTask:**
  `HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\<PackageFamilyName>\<TaskId>`
  `State=1` (DWORD). O TaskId sai do manifesto (`Get-AppxPackageManifest`).
- **Serviço comum:** `Stop-Service` + `Set-Service -StartupType Disabled` (ou `Manual`, se um app precisar abrir sob
  demanda).
- **Serviço de app MSIX** (`Set-Service`/`sc config` dão acesso negado):
  `HKLM\SYSTEM\CurrentControlSet\Services\<nome>` `Start=3` (manual) ou `4` (desativado). Ele volta a Automático
  quando o app se atualiza (R20): conferir depois de atualizar.
- **Listar tudo: `scripts/inicializacao.ps1 -Tudo`** (Run/RunOnce de HKCU e HKLM, 32 bits, Run de política, pastas
  Inicializar, startupTask da Store, serviços automáticos e tarefas de logon/boot de terceiros; coluna Rodando).
  **Desligar: `-Desligar '<Id>'`**, que escreve no `StartupApproved`/`State` (ou serviço em Manual, tarefa
  desabilitada) com ponto de restauração e registro para `desfazer.ps1`. RunOnce e Run de política não têm
  interruptor: só apagando, e isso se pergunta. Não usar `Win32_StartupCommand` (não lista a Run de 32 bits da HKLM).

## Como apresentar ao usuário
Tabela com programa, RAM/CPU, o que ele faz e a sugestão (desligar, manual, manter). O usuário escolhe; nada sai sem
a escolha. Candidatos frequentes: launchers de jogos, clientes de torrent e de nuvem, servidores de mídia, software de
periféricos e RGB (manter o que controla ventoinhas), painéis de driver, updaters em modo automático, serviços de
apps de IA que sobem sozinhos, agentes de acesso remoto que não são usados.

## Busca do Windows: excluir pasta do índice
- A política `Policies\...\Windows Search\PreventIndexingCertainPaths` **não** virou regra (testado com o serviço
  reiniciado). Não usar.
- **Não gravar regra em `WorkingSetRules`** (em `CrawlScopeManager\Windows\SystemIndex`). Como SYSTEM a escrita
  passa, mas o índice **não carrega** a regra: um arquivo novo na pasta "excluída" foi indexado em 2 min. Depois, nem
  o SYSTEM consegue apagar a chave. O registro é só cópia do que o indexador guarda.
- **Caminho que funciona: o painel.** `control.exe srchadmin.dll` → Modificar → desmarcar a pasta. É o usuário quem
  clica, em 30 s.
- **Por script (desde 09/12/2026):** `scripts/indice-busca.ps1 -Excluir <pasta>` faz o mesmo que o painel pela API COM (`ISearchCrawlScopeManager`), com desfazer e conferência; `-Listar` mostra as regras. A ordem da vtable foi conferida (um método fora de ordem fazia o "salvar" chamar o `RevertToDefaultScopes`) e a autoconferência roda antes de toda escrita.
- Como provar uma exclusão: contar no índice uma pasta pequena dentro dela (`ADODB` com `Search.CollatorDSO`,
  `SCOPE='file:C:/...'`, com `TOP` para não estourar o tempo) e criar um arquivo novo lá para ver se é indexado.
- `Restart-Service WSearch` pode deixar a busca **parada** (os filtros não respondem e o start falha). Sempre
  conferir o estado e religar com `Start-Service`.
- O `CSearchManager` não tem IDispatch: não dá para chamar pelo PowerShell sem interop. Nunca montar a vtable à mão
  (a ordem errada chama `Reset` e apaga o índice).

## Outras armadilhas
- **Phone Link volta depois do reinício:** `CrossDeviceResume\Configuration` `IsResumeAllowed=0` não impede o
  `CrossDeviceResume.exe` (filho do `sihost`). Caminho: Configurações → Bluetooth e dispositivos → Dispositivos
  móveis, ou "apps em segundo plano" desligados (ver `catalogo-ajustes.md`).
- **Listar a inicialização lendo o registro direto**: `Run` e `RunOnce` de HKCU e HKLM, mais
  `HKLM\SOFTWARE\WOW6432Node\...\Run` e as pastas Inicializar. O `Win32_StartupCommand` deixou passar um painel de
  periférico que subia pela `Run` de 32 bits (com `requireAdministrator`, abria UAC no boot de todas as contas); o
  desligar dele fica em `StartupApproved\Run32`.
- **Medido depois de um reinício com a inicialização enxuta:** pools do kernel de 7,9 GB para 0,96 GB, memória
  comprometida de 39 GB para 22,5 GB; tudo o que foi desligado continuou desligado, menos o Phone Link.
