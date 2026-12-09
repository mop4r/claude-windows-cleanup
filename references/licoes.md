# Lições (regras numeradas; só acrescentar, nunca renumerar)

Cada regra saiu de um erro real numa limpeza de verdade. Formato: `R<n> (data): regra. **Por quê:** o que aconteceu.
**Como aplicar:** o que fazer.`

R1 (2026-10-20): nunca apagar `%TEMP%\claude\` nem item do %TEMP% usado por processo vivo. **Por quê:** a limpeza de
"itens com mais de 1 dia" apagou a pasta temporária e o arquivo-sinal de outra sessão que fazia um resgate de disco
havia 5 dias; o vigia quebrou e o PC deixou de ficar acordado. **Como aplicar:** conferir as outras sessões, depois
`Get-CimInstance Win32_Process` filtrando `CommandLine -match 'Temp'`; corte de 7 dias; excluir `Temp\claude` sempre.

R2 (2026-10-20): função PowerShell nunca com nome de alias. **Por quê:** `function Rm` perdeu para o alias `rm`
(= `Remove-Item` sem `-Recurse`), e com `SilentlyContinue` metade da limpeza não rodou nem deu erro. **Como
aplicar:** `Apagar`/`Mover`; conferir com `Get-Alias <nome>`; imprimir o resultado de cada item.

R3 (2026-10-20): medir o tamanho alocado (`GetCompressedFileSizeW`), não o `st_size`. **Por quê:** o cache VFS do
rclone mostrava 273 GB e ocupava 12 GB (arquivos esparsos: o `vfsMeta` lista só os trechos baixados). **Como
aplicar:** `scripts/tamanho_real.py`.

R4 (2026-10-20): cache de nuvem só sai depois de provar que é cópia. **Por quê:** pode ter upload pendente. **Como
aplicar:** rclone: `vfsMeta/*` com `"Dirty": false` e `Fingerprint`; arquivo "inteiro" = os intervalos `Rs` cobrem
`[0, Size]`. Google Drive (DriveFS): copiar os `.db` e conferir `mirror_sqlite.db` (`pending_uploads`,
`queued_uploads`, `mirror_item`) e `metadata_sqlite_db` (`operations`, `local_stable_ids`) vazios, e
`root_preference_sqlite.db.roots` vazio (sem pasta em backup). Desinstalar: `uninstall.exe --silent --force_stop`
(3010 = ok, pede reinício).

R5 (2026-10-20): `Service Worker\ScriptCache` e `Service Worker\Database` do Chrome nunca saem separados. **Por
quê:** apagar só o ScriptCache deixou o registro apontando para scripts inexistentes; as extensões MV3 (Dark Reader)
travaram em "Loading, please wait" e cobriram as páginas (player preto, sem ícones nem avatares). **Como aplicar:**
não apagar nenhum dos dois. Se já quebrou: com o perfil descarregado (testar renomeando a pasta), apagar os dois e
abrir o perfil.

R6 (2026-10-20): `git gc` num repositório de sincronização falhou por objetos soltos corrompidos (RAM instável).
**Como aplicar:** não mexer em repositório de sync ou backup durante a limpeza; relatar ao usuário.

R7 (2026-10-20): `.venv` guarda caminhos absolutos e quebra ao mover; o `pip` dele morre se o Python base mudou.
**Como aplicar:** antes de apagar, gerar `requirements-congelado.txt` lendo `site-packages/*.dist-info/METADATA`
(Name/Version), não pelo `pip freeze`.

R8 (2026-10-20): pasta de extensão descompactada do Chrome (carregada em modo desenvolvedor a partir da home) não se
move. **Como aplicar:** `grep` do caminho em `User Data\*\Secure Preferences` antes de mover qualquer pasta da home.

R9 (2026-10-20): curl do Git Bash deu `(43) bad argument` em HTTPS, um falso alarme de rede. **Como aplicar:** testar
a rede com `C:\Windows\System32\curl.exe` ou `Invoke-WebRequest`.

R10 (2026-10-20): Chrome headless lançado por `Start-Process chrome.exe` sai na hora como lançador e não gera o
screenshot. **Como aplicar:** para comparar com um perfil limpo, usar
`ms-playwright\chromium_headless_shell-*\...\chrome-headless-shell.exe --screenshot`, com `--user-data-dir`
temporário, e encerrar pelo nome desse perfil.

R11 (2026-10-20): o PC pode ter mais de um usuário. `Remove-AppxPackage -AllUsers`, política em HKLM e tarefa
agendada valem para **todas** as contas. **Por quê:** apps foram removidos e `DisableFileSyncNGSC` foi ligado pensando
só em uma conta, mas outra conta usava o OneDrive de verdade (148 arquivos); ao desfazer a política, as duas tarefas
de atualização dela se perderam (o OneDrive recria). **Como aplicar:** antes de remover app ou ligar política, medir o
uso em **cada** `C:\Users\<u>\AppData\Local\Packages\<PFN>` e nas pastas do programa; se outra conta usa, remover só
para a conta atual (`Remove-AppxPackage` sem `-AllUsers`, política em HKCU).

R12 (2026-10-21): armadilhas do benchmark. **Por quê:** (a) o GravityMark em D3D12 não abre numa RX 590 (Polaris,
nível 12_0): mostra o diálogo "can't create 0 adapter / Initialization error", que fica escondido atrás das janelas e
parece travamento; (b) o `7zr.exe` é 32 bits: roda 1 thread e para no meio; (c) com `powershell -File`,
`-Apis d3d12,vk,gl` chega como um texto só; (d) tarefa de mais de 10 min presa ao terminal morre no timeout da
ferramenta. **Como aplicar:** em placa assim, só `d3d11, vk, gl`; CPU com `7zip\extra\x64\7za.exe b`; separar as APIs
por vírgula dentro do script; lançar com `Start-Process powershell -WindowStyle Hidden` e acompanhar pelo log; se
"travar", tirar um print antes de concluir.

R13 (2026-10-21): o AMDVBFlash/ATIFlash 2.93 (para Polaris) não roda: o Windows 11 bloqueia o driver `atillk64.sys`
pela **lista de drivers vulneráveis da Microsoft** (aparecem 3 janelas: duas "Um driver não pode ser carregado neste
dispositivo" e uma "Windows OS Requirements"). **Não** desligar a lista para contornar. **Como aplicar:** para copiar
a BIOS de vídeo, usar o GPU-Z pela interface (seta ao lado de "BIOS Version" → Save to file); o `GPU-Z -dump` gera só
um relatório XML. Sempre que um programa abrir janelas, tirar print e fechá-las por `WM_CLOSE`, sem deixar nada na
tela do usuário.

R14 (2026-11-13): atualizar o RivaTuner (RTSS) ou o MSI Afterburner só com o RTSS **fechado**, e conferir depois que
`RTSSHooks.dll` e `RTSSHooks64.dll` existem na pasta de instalação. **Por quê:** o RTSS foi atualizado (winget) com
ele rodando; as duas DLLs de gancho ficaram em uso e a troca ficou agendada para o reinício. No reinício seguinte as
duas sumiram, e desde então todo início do Windows mostrava "RTSSHooks.dll não foi encontrado, a instalação está
corrompida!". **Como aplicar:** fechar o RTSS antes (`Stop-Process` não fecha, ele roda elevado: pedir ao usuário ou
aceitar o UAC do instalador), `winget install --id Guru3D.RTSS --version <v> --force --silent` e listar
`RTSSHooks*.dll`. Conserto: reinstalar a mesma versão devolveu as duas DLLs.

R15 (2026-11-13): comando para o WSL com variável de shell (`for d in ...; rm -rf "./$d"`) vai sempre por **arquivo
de roteiro** (`wsl ... bash /mnt/c/.../roteiro.sh`), com lista fechada, recusa de nome vazio e caminho absoluto;
nunca por `bash -c '...'` saindo do Git Bash. **Por quê:** o `$d` chegou vazio ao WSL; o laço imprimiu 40 vezes "nao
existe" e só a checagem de existência impediu um `rm -rf ./` na pasta de trabalho de outra sessão. **Como aplicar:**
gravar o roteiro num arquivo, conferir no começo que `pwd -P` é a pasta esperada e, no fim, que as pastas a manter
continuam lá.

R16 (2026-11-13): antes e depois de cada limpeza, medir o C: e comparar com a medida anterior da própria conversa;
queda sem explicação se investiga na hora. **Por quê:** o C: caiu de 22 GB para 1,9 GB em uma hora porque outra
sessão gravava imagens de disco de 6 a 8 GB no WSL (`/root`, `/tmp`); o `ext4.vhdx` cresce e não encolhe. O `du`
como usuário comum não enxerga `/root`: medir com `wsl -u root`. **Como aplicar:**
`find / -xdev -type f -mmin -150 -size +200M` como root mostra o que cresceu; avisar a sessão dona (não apagar o que
é dela) e sugerir outro disco para imagem grande. O espaço só volta ao C: compactando o vhdx com o WSL parado. Ponto
de restauração: conferir `vssadmin list shadowstorage` antes de prometer ganho (com disco baixo o Windows já apaga
sozinho).

R16b (2026-11-16): `Get-ChildItem` do PowerShell em pasta do sistema derrubou um PC três vezes (tela azul 0x3B em
`FLTMGR.SYS`, com `wcifs` na pilha), inclusive ao medir sobras (`Get-ChildItem C:\ -Force`). **Como aplicar:** medir
e listar `C:\`, `C:\Windows\*` e afins só com Python (`mapear_disco.py`, `tamanho_real.py`) ou Bash. Depois de uma
queda atribuída a um comando, não rodar variante parecida dele: trocar de ferramenta.

R17 (2026-11-19): ao investigar RAM alta, procurar **sobras órfãs de sessões de desenvolvimento** antes de culpar
programas: `tail -f`/`grep --line-buffered` de vigias relançados sem matar o anterior, `bash` com pai morto, e
servidores de dev (`ng serve`, `esbuild --service`) que não escutam porta nenhuma. **Por quê:** num PC com 21 dias
ligado, 15,7 GB, 0,4 GB livre e commit 43/53 GB, havia 30 `tail` + 31 `grep` + 5 `bash` de vigia órfãos e 3
`ng serve` antigos somando ~3,2 GB; e o pool paginado estava em 6,3 GB, com `Toke` em 1,8 GB (tokens acumulados pela
criação de processos ao longo de semanas). **Como aplicar:** `scripts/orfaos.ps1`; mostrar a lista ao usuário antes
de matar (podem ser de outras sessões) e recomendar reiniciar quando o uptime passar de ~2 semanas, que zera os pools.

R18 (2026-11-19): para saber se um `tail`/`grep`/`sed` do Git Bash é órfão, usar o parentesco do próprio Git Bash
(`ps -W`: PID, PPID e WINPID), nunca o `ParentProcessId` do Windows. **Por quê:** cada estágio de um pipe do MSYS nasce
de um processo de fork que morre logo; no Windows o pai aparece morto mesmo com a vigia viva. Uma vigia de outra
sessão, com 15 min de vida, quase foi encerrada como órfã. **Como aplicar:** `scripts/orfaos.ps1` já faz isso
(CERTEZA só com o `ps -W` confirmando); à mão, órfão é PPID MSYS > 1 que não aparece no `ps -W`.

R19 (2026-11-23): ao criar ponto de restauração por WMI (`SystemRestore.CreateRestorePoint`), esperar o ponto aparecer
na lista antes de dizer que falhou. **Por quê:** a criação devolveu 0 e a conferência imediata (maior
`SequenceNumber`) não achou o ponto novo; ele apareceu segundos depois, e o script acusou falha falsa. **Como
aplicar:** `New-PontoRestauracao` confere em laço por até 90 s. Para passar do limite de 1 ponto por 24 h, zerar
`SystemRestorePointCreationFrequency` só durante a criação e devolver o valor de antes no `finally`; código
1058/0x80070422 = proteção do sistema desligada.

R20 (2026-11-23): serviço de app da Store (MSIX) posto em Manual volta a Automático quando o app se atualiza. **Por
quê:** o serviço de sandbox de um app de IA foi para `Start=3` e estava Automático e rodando quatro dias depois, após
uma atualização do app. **Como aplicar:** depois de atualizar app da Store, rodar `inicializacao.ps1 -Tudo` e
reaplicar pelo `-Desligar`; o startupTask (`State=1`) não volta, só o serviço.

R21 (2026-12-01): antes de apagar prova de falha (cópia de repositório git corrompido, minidump, WATCHDOG,
`tmp_pack_*` de fetch que falhou), guardar o pedaço pequeno que prova o defeito e perguntar se a investigação acabou.
**Por quê:** 4,5 GB de uma `.git` corrompida (com o objeto quebrado dentro) e 5 minidumps de tela azul foram apagados
para liberar espaço; no dia seguinte foi preciso o arquivo exato para reproduzir a corrupção, e só sobrou o log.
**Como aplicar:** do repositório corrompido, copiar o objeto citado no log (`objects/<2>/<38>`, alguns MB) para uma
pasta de diagnóstico em outro disco antes de apagar o resto; dumps só depois de a investigação do assunto terminar.

R22 (2026-12-01): em toda varredura de desempenho, conferir que o plano de energia ativo não estaciona os P-cores
(`CPMINCORES` = 100%). **Por quê:** o plano "Desempenho Máximo" estava com 4%, e o Windows rodava a carga de todos os
núcleos só nos E-cores: −40% no 7-Zip, e ninguém viu porque o nome do plano parecia certo. **Como aplicar:**
`powercfg /query SCHEME_CURRENT SUB_PROCESSOR CPMINCORES`; fora de 0x64, ajustar (`references/desempenho.md`,
"Conferir sempre") e provar com carga e uso por CPU. Repetir depois de atualização do Windows e de troca de plano.

R22b (2026-12-02): ao procurar o que encheu o C:, olhar a pasta temporária de cada sessão do Claude
(`%LOCALAPPDATA%\Temp\claude\<id>\<sessão>\scratchpad`), não só o `%TEMP%` solto. **Por quê:** testes de estabilidade
da CPU deixaram 12 GB em pastas de reprodução no scratchpad de uma sessão já encerrada; o C: foi de 68,8 para 48,9 GB
em um dia. **Como aplicar:** medir por sessão (soma por pasta, com `tamanho_real.py`); sessão encerrada e sem processo
usando a pasta: o que for prova vai para outro disco com contagem e bytes conferidos, o resto se apaga. Teste que
gera GB nasce fora do C: (D3).

R23 (2026-12-07): `esbuild.exe --service` marcado CERTEZA pelo `orfaos.ps1` ("servidor de dev solto sem porta") pode
ser o motor de um `ng serve` **vivo**: a porta é do `node`, não do esbuild, e a raiz que o script aponta pode ser o
próprio servidor. **Por quê:** encerrar a "raiz solta" derrubou o `ng serve` que estava sendo mostrado ao usuário.
**Como aplicar:** antes de encerrar um esbuild, conferir se algum `node` da mesma pasta (`CommandLine` com o caminho
do repo) escuta a porta do servidor (`Get-NetTCPConnection -State Listen -OwningProcess`); se escuta, não é órfão.
Depois de encerrar qualquer coisa, conferir que o servidor ainda responde. (O `orfaos.ps1` já olha a árvore toda a
partir da raiz.)

R24 (2026-12-09): script da skill com parâmetro de lista (`-Extras A,B`) separa por vírgula e confere contra o catálogo dentro do script (`Resolve-NomesExtras`), nunca com `ValidateSet`. **Por quê:** chamado por `powershell -File`, como a skill manda, `A,B` chega como um texto só (R12c); o `ValidateSet` recusava a lista inteira, no `ajustes.ps1` novo e no `telemetria.ps1` antigo, e os testes de função passavam. **Como aplicar:** todo script novo com lista usa `Resolve-NomesExtras` (ou o mesmo padrão) e ganha um teste que o chama num processo novo por `-File` com `A,B` e com um nome inválido.

R25 (2026-12-09): interop COM declarado à mão (`ISearchCrawlScopeManager` e afins) segue a ordem da vtable da fonte oficial, método por método, e toda escrita passa antes por uma autoconferência só de leitura com respostas que **discriminam** (ex.: `C:\Users` dentro do escopo e `C:\Windows` fora), inclusive no desfazer. **Por quê:** o `EnumerateScopeRules` foi declarado no fim, e não depois do `RemoveScopeRule`; cada método dali em diante chamava o vizinho, e o "SaveAll" chamaria o `RevertToDefaultScopes`, que apaga as regras do índice. A autoconferência pegou (o `C:\Windows` deu "dentro") antes de qualquer escrita. **Como aplicar:** ao mexer na declaração, rodar `indice-busca.ps1 -Listar` e conferir que a autoconferência passa; nunca tirar o `Assert-InteropBusca` das funções que escrevem.
