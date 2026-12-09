# Catálogo de ajustes: comparação com o Atlas OS (08/12/2026)

Fonte: github.com/Atlas-OS/Atlas, commit `b0b090c` (01/12/2026), lido inteiro: os 175 ajustes de instalação
(`Scripts/Tweaks`), os 91 interruptores (`Toggles` e os atalhos `.cmd` da área de trabalho) e os módulos e scripts de
operação, cerca de 41 mil linhas, em 8 partes conferidas arquivo por arquivo. Os relatórios completos, com
arquivo:linha de cada item, ficam fora da skill (ver o fim). **O Atlas é GPL-3:** chave, valor e comando são fatos e
podem entrar aqui; código dele não se copia, nem para a cópia pública (MIT). O que for aproveitado se reescreve.

**Implementado em 09/12/2026:** a seção 1 inteira está na base e nos extras do `telemetria.ps1`; a privacidade da
seção 2 virou extras do `telemetria.ps1` (`Spotlight`, `IAApps`, `AgenteConfiguracoes`, `AreaTransferenciaNuvem`,
`HistoricoAtividades`, `SincronizarConfiguracoes`, `Fala`, `CameraBloqueio`, `TelemetriaApps`, `PermissoesApps`,
`Proximidade`); o resto da seção 2 que é registro virou o **`scripts/ajustes.ps1`** (tabela abaixo); do método, os
itens 1 (`scripts/deprovisionar.ps1`), 2 (`desfazer.ps1 -Verificar`), 3 (já relia; agora também apagar valor, criar e
apagar chave com desfazer) e 4 (`Remove-ArquivosDiretos`); em 09/12 também os itens 5 (`contas.ps1`), 6 (`Get-PcGerenciado`), 7 (as ferramentas já eram chamadas pelo caminho completo), 8 (`indice-busca.ps1`) e a tarefa protegida pela API COM. Continuam manuais: placa de rede, "permitir desligar o
dispositivo", plano de energia, `cleanmgr /sagerun`, cache do Iniciar, alias do Python, reparo e diagnóstico, e os
itens 5 a 9 do método.

| `ajustes.ps1 -Extras` | O que muda |
|---|---|
| `ExtensoesOcultos`, `AutoPlay` | mostra extensão e arquivo oculto; AutoPlay desligado (só a conta atual) |
| `ReabrirSessao`, `AssistenciaRemota`, `WebDesconhecida`, `AnonimoRede`, `TelaAzulLegivel` | segurança e conveniência (seção 2) |
| `UpdateSemReiniciar`, `UpdateAvisar`, `DriverSoFabricante`, `SemInsider`, `DevHomeOutlook` | Windows Update sem desligar nada |
| `AtrasoInicializacao`, `IndexacaoEnergia`, `ManutencaoSemAcordar`, `InicializacaoRapida`, `MouseSemAceleracao`, `FecharAppTravado`, `ArquivamentoApps`, `SensorArmazenamento` | desempenho, energia e disco |

`ajustes.ps1` tem `-Listar`, `-Simular` e o mesmo ponto de restauração e desfazer do `telemetria.ps1`; lote só com
itens da conta atual (HKCU) roda sem administrador. Catálogo em `scripts/lib/CatalogoAjustes.ps1`.

O Atlas é um "Windows modificado" para instalar de uma vez, com lista fixa. Esta skill faz ajustes pontuais num PC
em uso. Por isso **tudo aqui é "perguntar antes"**, um item por vez, salvo o que está marcado "base" (entra no
`telemetria.ps1` sem perguntar, como o resto da base) e, antes de qualquer ajuste, o ponto de restauração e o registro
de desfazer de sempre.

## 1. Completar o que já fazemos (base, baixo risco)
| O que | Chave / comando | Onde entra |
|---|---|---|
| ID de publicidade também na máquina | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo` `Enabled=0` | `telemetria.ps1` base (hoje só HKCU e a política) |
| CEIP do App-V | `HKLM\SOFTWARE\Policies\Microsoft\AppV\CEIP` `CEIPEnable=0` | `telemetria.ps1` base |
| Opt-out de telemetria do .NET e do PowerShell para todas as contas | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment` `DOTNET_CLI_TELEMETRY_OPTOUT=1` (String); `POWERSHELL_TELEMETRY_OPTOUT=1` com escopo `Machine` | `telemetria.ps1` base (hoje só `User`) |
| Relatório de uso da manutenção crítica | apagar o valor `HKLM\SYSTEM\CurrentControlSet\Control\Ubpm` `CriticalMaintenance_UsageDataReporting` | `telemetria.ps1` base |
| Logs ETL do DiagTrack que sobram depois de desligar | apagar `DiagTrack*` em `%ProgramData%\Microsoft\Diagnosis\ETLLogs\AutoLogger` e `ShutdownLogger`, recusando reparse point | `telemetria.ps1` base, depois do serviço parado |
| Copilot: tirar o app, não só a política | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` `RemoveMicrosoftCopilotApp=1` | extra `Copilot` |
| Busca na web: o que falta no Pro | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer` `DisableSearchBoxSuggestions=1` (máquina; sem ela, `ConnectedSearchUseWeb` sozinho não tira a web); `...\Windows Search` `EnableDynamicContentInWSB=0`, `AllowSearchToUseLocation=0`; HKCU `SearchSettings` `IsAADCloudSearchEnabled=0`, `IsMSACloudSearchEnabled=0`, `IsDeviceSearchHistoryEnabled=0`, `IsDynamicSearchBoxEnabled=0` | extra `BuscaNuvem` |
| Spotlight e dicas (completa o conteúdo sugerido) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` `DisableCloudOptimizedContent=1`, `DisableSoftLanding=1`, `DisableWindowsSpotlightFeatures=1` (e as variantes `...WindowsWelcomeExperience`, `...OnActionCenter`, `...OnSettings`), `DisableThirdPartySuggestions=1`; `Policies\Explorer` `AllowOnlineTips=0` | extra `ConteudoSugerido` (Spotlight: perguntar, há quem goste do papel de parede) |
| Hibernação desligada some do menu | `HKLM\...\Explorer\FlyoutMenuSettings` `ShowHibernateOption=0` junto com `powercfg /h off` | `SKILL.md` (item "Hibernação") |

## 2. Novos, oferecer (perguntar, com o efeito colateral)
### Privacidade e IA
| O que | Chave | Efeito colateral |
|---|---|---|
| IA do Bloco de Notas e do Paint | `HKLM\SOFTWARE\Policies\WindowsNotepad` `DisableAIFeatures=1`; `HKLM\...\CurrentVersion\Policies\Paint` `DisableCocreator=1`, `DisableImageCreator=1`, `DisableGenerativeFill=1` | só some a IA; política sobrevive a atualizar o app |
| Agente de IA das Configurações (Copilot+) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI` `DisableSettingsAgent=1` | busca por linguagem natural nas Configurações some |
| Área de transferência e mensagens sem nuvem | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System` `AllowCrossDeviceClipboard=0`; `...\Messaging` `AllowMessageSync=0` | Win+V local continua; perde sincronizar entre aparelhos (máquina inteira) |
| Histórico de atividades | `...\Policies\Microsoft\Windows\System` `EnableActivityFeed=0` | linha do tempo some (já zeramos Publish/Upload) |
| Sincronização de configurações | `HKLM\...\SettingSync` `DisableSettingSync=2`, `DisableSettingSyncUserOverride=1`, `DisableWindowsSettingSync=2`; HKCU `SettingSync\Groups\*` `Enabled=0` | tema e senhas não acompanham a conta Microsoft em outro PC |
| Fala e idioma | HKCU `OnlineSpeechPrivacy` `HasAccepted=0`; `HKLM\...\Speech` `AllowSpeechModelUpdate=0`; `HKCU\Control Panel\International\User Profile` `HttpAcceptLanguageOptOut=1` | ditado online para |
| Câmera na tela de bloqueio | `...\Policies\Microsoft\Windows\Personalization` `NoLockScreenCamera=1` | |
| Telemetria de apps de terceiros | Office: HKCU `Policies\Microsoft\office\16.0\common` `sendcustomerdata=0`, `qmenable=0`, `office\common\clienttelemetry` `sendtelemetry=3`; NVIDIA: `HKCU\Software\NVIDIA Corporation\NVControlPanel2\Client` `OptInOrOutPreference=0`; MSRT: `HKLM\SOFTWARE\Policies\Microsoft\MRT` `DontReportInfectionInformation=1` | só se o app existir |
| Permissões de app por padrão | `ConsentStore\appDiagnostics` e `userAccountInformation` `Value=Deny` | apps perdem acesso a esses dados |
| Compartilhamento por proximidade | `CDP` `NearShareChannelUserAuthzPolicy=0`, `CdpSessionUserAuthzPolicy=1` | |

### Segurança e conveniência
| O que | Chave / comando | Efeito colateral |
|---|---|---|
| Mostrar extensão e arquivo oculto | HKCU `Explorer\Advanced` `HideFileExt=0`, `Hidden=1` | `fatura.pdf.exe` deixa de se disfarçar |
| AutoPlay desligado | HKCU `Explorer\AutoplayHandlers` `DisableAutoplay=1` | pendrive e câmera não abrem nada sozinhos |
| Não reabrir a sessão sozinho depois do update | `HKLM\...\Policies\System` `DisableAutomaticRestartSignOn=1` | o PC espera a senha após reiniciar |
| Assistência Remota | `HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance` `fAllowToGetHelp=0`, `fAllowFullControl=0` + `netsh advfirewall firewall set rule group="Remote Assistance" new enable=no` | só quem usa a Assistência Remota do Windows perde (AnyDesk e afins não mudam) |
| Não procurar na web por extensão desconhecida | `HKLM\...\Policies\Explorer` `NoInternetOpenWith=1` | |
| Enumeração anônima de compartilhamentos | `HKLM\SYSTEM\CurrentControlSet\Control\Lsa` `RestrictAnonymous=1` | em rede antiga com compartilhamento anônimo, conferir antes |
| Tela azul legível | `HKLM\SYSTEM\CurrentControlSet\Control\CrashControl` `DisplayParameters=1` | **não** copiar o resto do Atlas aqui (`CrashDumpEnabled=3`, `AutoReboot=0`): os dumps locais servem de diagnóstico |

### Windows Update (sem desligar nada)
| O que | Chave | Efeito colateral |
|---|---|---|
| Não reiniciar com gente logada | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU` `NoAutoRebootWithLoggedOnUsers=1`, `AUPowerManagement=0` | o reinício espera; atualizações continuam |
| Avisar antes de baixar | `...\WindowsUpdate\AU` `AUOptions=2` | precisa de alguém para aceitar; só em PC com dono atento |
| Driver só do fabricante | `...\WindowsUpdate` `ExcludeWUDriversInQualityUpdate=1` (mais `DriverSearching` `SearchOrderConfig=0`) | o Update deixa de trocar o driver da GPU por um antigo; quem cuida dos drivers passa a ser `drivers.md` |
| Sem Insider e sem link do Media Creation Tool | `...\WindowsUpdate` `ManagePreviewBuilds=1`, `ManagePreviewBuildsPolicyValue=0`; `HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings` `HideMCTLink=1` | |
| Dev Home e Outlook não voltam pelo Update | apagar `HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate` e `...\OutlookUpdate`; `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate` e `...\OutlookUpdate` `workCompleted=1` | junto com o debloat (`debloat.md`) |

### Desempenho, energia e disco
| O que | Chave / comando | Efeito colateral |
|---|---|---|
| Sem atraso dos apps de inicialização | HKCU `Explorer\Serialize` `StartupDelayInMSec=0` | todos sobem juntos: em HD mecânico pode piorar |
| Indexação respeita o modo de energia | `HKLM\Software\Microsoft\Windows Search\Gather\Windows\SystemIndex` `RespectPowerModes=1` | notebook: indexa menos na bateria |
| Manutenção não acorda o PC | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance` `WakeUp=0` | a manutenção roda quando o PC já estiver ligado |
| Inicialização rápida desligada | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power` `HiberbootEnabled=0` | boot um pouco mais lento; desligar passa a desligar de verdade (bom com dual-boot e para drivers) |
| Economia de energia da placa de rede | na chave do driver (`Class\{4d36e972-e325-11ce-bfc1-08002be10318}\000N`) `AutoDisableGigabit`, `ApCompatMode`, `SipsEnabled`, `ReduceSpeedOnPowerDown`, `DMACoalescing` = 0 | só com queda ou latência medida; notebook gasta mais. **Não é tweak de Nagle** |
| "Permitir desligar este dispositivo para economizar energia" | desmarcar em cada dispositivo que oferece | só desktop, ou se algo USB desconecta |
| Plano de energia: os três ajustes do Atlas | cópia do Equilibrado com, na tomada: NVMe `0012ee47-9041-4b5d-9b77-535fba8b1442`/`fc7372b6-ab2d-43ee-8797-15e9841f2cca`=0, estados de limitação da CPU `54533251-82be-4824-96c1-47b60b740d00`/`3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb`=0, tela nunca desliga `7516b95f-...`/`3c0bc021-...`=0 | referência: seguimos no "Desempenho Máximo" com `CPMINCORES`=100% (`desempenho.md`); em Modern Standby só o Equilibrado e cópias dele aparecem |
| Aceleração do mouse (jogo) | `HKCU\Control Panel\Mouse` `MouseSpeed=0`, `MouseThreshold1=0`, `MouseThreshold2=0` | muda a sensação do mouse no Windows todo |
| Atalhos de acessibilidade em jogo | Teclas de Aderência (já no catálogo) e o atalho do Alto Contraste | |
| Fechar app travado mais rápido no desligar | `HKCU\Control Panel\Desktop` `HungAppTimeout=2000`, `WaitToKillAppTimeOut=2000` | app lento para salvar pode perder o que não salvou |
| Arquivamento de apps da Store | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Appx` `AllowAutomaticAppArchiving=0` | app pouco usado não é arquivado (ocupa disco) |
| Limpeza de disco do Windows por categoria | `cleanmgr /sagerun:64` com `StateFlags0064` só nas categorias seguras (Active Setup Temp, BranchCache, RetailDemo, miniaturas); **nunca** minidumps nem relatórios de erro durante investigação (R21) | |
| Sensor de Armazenamento configurado | HKCU `StoragePolicy` `01=1`, `2048=30`, `04=1`, `32=0` (Downloads nunca), `02=0` e `128=0` (OneDrive nunca) | o Windows passa a apagar temp sozinho; nunca ligar a limpeza de Downloads |
| Cache travado do Iniciar e da busca | apagar `TempState` e `LocalState\*Cache*` do pacote (`StartMenuExperienceHost`, `Windows.Search`), como o usuário, com o processo encerrado | só quando o Iniciar ou a busca travam; o Windows recria |
| Alias do Python da Store | desligar `python.exe`/`python3.exe` em Configurações → Aliases de execução de aplicativo | PC de dev: digitar `python` deixa de abrir a Store |

### Reparo e diagnóstico (sob demanda)
- `dism /Online /Cleanup-Image /RestoreHealth` e depois `sfc /scannow` quando há sinal de corrupção. O Atlas também
  repara sozinho no erro `0x800F0831` de recurso opcional. Antes, conferir que `BITS`, `CryptSvc` e `TrustedInstaller`
  não estão desativados (`Start=4`) e que não há reinício pendente de verdade (`RebootPending` pode estar velho).
- Erro 2502/2503 em instalador `.msi`: ACL raiz de `%WINDIR%\Temp` de volta ao padrão (SYSTEM e Administradores Full,
  CREATOR OWNER Full só herdado, Users só criar e gravar), sem recursão e conferindo cada regra.
- Diagnóstico do repositório de componentes: ler o fim do `CBS.log` sem travar o arquivo (`FileShare.ReadWrite`).

### Interface (só se o usuário pedir)
Menu de contexto clássico, Início, Galeria e Acesso Rápido do Explorer, flyouts antigos (volume, bateria, data),
Snap Layouts, gesto de borda, animações, ícone e texto de atalho, mensagens detalhadas de status, barra à esquerda,
lupa em vez da caixa de busca, sem Visão de Tarefas, "Abrir no Terminal", "Executar com prioridade", tamanho do
JPEG do papel de parede (`JPEGImportQuality=100`). Busca clássica do Explorer (apagar `TreatAs` de
`CLSID\{1d64637d-31e9-4b06-9124-e83fb178ac6e}`) só se aparecer o erro de runtime que ela corrige. Chaves exatas na
parte B dos relatórios.

## 3. O que o Atlas faz e não vamos copiar
| O que | Por quê |
|---|---|
| Resolução de timer forçada (`GlobalTimerResolutionRequests`), CPU sem estados ociosos (`IDLEDISABLE`), `SvcHostSplitDisable` em todo serviço | regra da skill: sem tweak sem ganho medido; temperatura e consumo sobem |
| Desligar SysMain e ReadyBoost, Bluetooth, impressão, SMB, descoberta de rede, compartilhamento, contêiner da NVIDIA, indexação | quebra recurso; ganho pequeno (`ram.md`) |
| Remover o Defender por pacote CBS, desligar mitigações de CPU (Spectre/Meltdown), FTH e VBS mesmo com UEFI lock | segurança. VBS segue o caminho da entrada de boot de jogos (`desempenho.md`) |
| Desligar Windows Update, pausar até o ano 3000, travar a versão (`TargetReleaseVersion`) | segurança |
| Pacote CBS "sem telemetria", lista fixa de ~52 apps com `-AllUsers`, remover a Store e o Edge | sem medir o uso por conta (R11); Store e WebView2 sustentam outros apps. Edge: só a pedido e mantendo o WebView2 |
| Desligar a Restauração do Sistema e o SleepStudy, esconder páginas e ícone do Defender (`UILockdown`) | tira a rede de segurança e o diagnóstico |
| Executar como TrustedInstaller | a skill roda como administrador comum; o que precisa de TI fica de fora |

## 4. Método que vale trazer para os scripts
1. **Impedir que app removido volte:** depois de remover para todas as contas, criar a chave
   `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\<PackageFamilyName>`. Assim o
   Windows Update não reinstala o app (hoje `debloat.md` manda remover de novo depois de cada atualização). Remover o
   Phone Link sozinho, depois dos outros: junto com eles, pode quebrar o Cross Device Experience Host.
2. **Checagem de desvio sem mudar nada** (`desfazer.ps1 -Verificar` ou script novo): lê `ajustes.jsonl` e diz o que
   ainda está aplicado e o que a atualização do Windows desfez. É o primeiro passo de `pos-atualizacao.md`.
3. **Reler depois de gravar:** registro, `Start` do serviço e estado da tarefa conferidos logo após a escrita. Serviço
   protegido descarta a escrita sem erro. Tarefa protegida que o `schtasks`/`Disable-ScheduledTask` não acha: tentar
   pela API COM `Schedule.Service`.
4. **Recusar reparse point antes de apagar:** varrer a árvore inteira primeiro (symlink e junction abortam, com teto
   de entradas e sem sair da raiz) e só então apagar. Vale para `%TEMP%`, caches e pastas de usuário.
5. **Contas reais:** listar perfis por `ProfileList` filtrando `^S-1-(5-21|12-1)-` (ignora contas de serviço e
   `.bak`); OneDrive e apps se medem em todas elas (R11).
6. **PC gerenciado:** detectar domínio, Entra ID ou MDM antes de política em HKLM; nesse caso, só HKCU e só com o
   usuário sabendo.
7. **Sem herdar o ambiente do usuário quando elevado:** chamar `System32\schtasks.exe`, `icacls.exe` e `powercfg.exe`
   pelo caminho completo, e `Add-Type` nunca compila em `%TEMP%`.
8. **Excluir pasta do índice de busca por programa:** a interface COM `ISearchCrawlScopeManager`
   (`AddUserScopeRule`, `SaveAll`) funciona. O Atlas faz isso por um C# próprio, e a nossa versão precisa ser escrita do
   zero (GPL). Resolve a pendência de `inicializacao.md`, que hoje depende do usuário clicar no painel.
9. **Sucesso parcial é falha parcial:** listar o que mudou e o que falhou, mesmo quando a ferramenta diz "ok".

Os relatórios completos (arquivo:linha de cada um dos ~600 itens, por parte) não estão neste repositório: refaça a
leitura no commit citado acima para conferir qualquer item.
