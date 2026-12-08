# Catálogo de ajustes (comparado com o optimizerDuck)

> Comparação mais nova e mais ampla, com o Atlas OS (08/12/2026): `catalogo-atlas.md`.

Fonte: github.com/itsfatduck/optimizerDuck (C#, lido em 19/11/2026, só leitura). O que ele tem e esta skill não
tinha, com a decisão tomada. **Tudo aqui é "perguntar antes"**, um item por vez, medindo antes e depois. Nada disso
entra em script automático sem o usuário escolher.

**Já entrou nos scripts:** ponto de restauração (`scripts/restauracao.ps1`), registro de desfazer durável por PC
(`scripts/lib/Ajustes.psm1`, `scripts/desfazer.ps1`), lista completa da inicialização com desligar
(`scripts/inicializacao.ps1`) e seis extras de privacidade e IA no `telemetria.ps1` (`-Listar`, `-Extras`).
O resto das tabelas abaixo continua só no catálogo.

## Infraestrutura copiada
| O que | Como ele faz | Decisão |
|---|---|---|
| Ponto de restauração antes de mudar | WMI `SystemRestore.CreateRestorePoint` (tipo 12, MODIFY_SETTINGS); trata o limite de 1 por 24 h (`SystemRestorePointCreationFrequency`) e a proteção desligada (`0x80070422`), e liga a proteção do C: se precisar | **Adotado** antes de qualquer lote de mudanças em serviço, registro ou política |
| Registro de desfazer por item | Grava o valor anterior de cada chave, serviço, tarefa e plano de energia; desfaz um item ou o lote | **Adotado**, num arquivo durável por PC (`estado/<PC>/ajustes.jsonl`) |
| Condições por item | Só oferece o ajuste se faz sentido: Windows 11 24H2+, marca da GPU/CPU, RAM mínima, serviço ou chave existe, Recall instalado | **Adotado** na varredura: não listar o que não se aplica ao PC |
| "Já está no estado desejado" | Detecta e não reaplica | Já feito (scripts idempotentes) |
| Inicialização: fontes | `Run` e `RunOnce` de HKCU e HKLM, as de 32 bits (`WOW6432Node`, `StartupApproved\Run32`/`RunOnce32`) e as duas pastas Inicializar | **Adotado**: o `Win32_StartupCommand` não lista a `Run` de 32 bits da HKLM (um painel de periférico escapou assim) |

## Privacidade e IA (completam o `telemetria.ps1`)
| Ajuste | Chave/valor | Decisão |
|---|---|---|
| AutoLoggers de diagnóstico | `HKLM\SYSTEM\CurrentControlSet\Control\WMI\Autologger\<nome>` `Start=0` (DiagTrack-Listener, SQMLogger, DiagLog, WdiContextLog, AppModel, CloudExperienceHostOobe, DataMarket, Cellcore, LwtNetLog, WiFiSession) | Oferecer. `DiagLog`/`WdiContextLog` alimentam o diagnóstico de problemas: manter em PC com histórico de tela azul |
| Copilot | `Policies\Microsoft\Windows\WindowsCopilot` `TurnOffWindowsCopilot=1`; `Advanced` `ShowCopilotButton=0` | Oferecer |
| Recall e Click to Do | `Policies\Microsoft\Windows\WindowsAI` `DisableAIDataAnalysis=1`, `AllowRecallEnablement=0`, `TurnOffSavingSnapshots=1`, `DisableClickToDo=1` | Oferecer (só com Recall instalado / 24H2+) |
| Cortana e busca na nuvem | `Policies\...\Windows Search` `AllowCortana=0`, `AllowCloudSearch=0`, `ConnectedSearchUseWeb=0` | Oferecer |
| Localização e sensores | `Policies\...\LocationAndSensors` `DisableLocation=1`, `DisableSensors=1` | **Não** em notebook (fuso automático, achar o aparelho). Só desktop, perguntando |
| Encontrar meu dispositivo | `Policies\...\FindMyDevice` `AllowFindMyDevice=0` | **Não** em notebook |
| Otimização de Entrega (P2P) | `Policies\...\DeliveryOptimization` `DODownloadMode=0` | Oferecer |
| Conteúdo sugerido | `ContentDeliveryManager` `SubscribedContent-338387/338388/338389/353698Enabled=0`, `SystemPaneSuggestionsEnabled=0` | Oferecer (completa o `debloat.md`) |
| Botão "Reunir agora", Notícias e interesses | `HideSCAMeetNow=1`; `Dsh` `AllowNewsAndInterests=0` | `Dsh` é protegida (ver `debloat.md`): remover o pacote |

## Desempenho e RAM
| Ajuste | Chave/valor | Decisão |
|---|---|---|
| Apps em segundo plano | `HKCU\...\BackgroundAccessApplications` `GlobalUserDisabled=1` | Oferecer: corta apps da Store rodando escondidos (Phone Link, Widgets). Quebra notificação de app da Store (WhatsApp da Store, Teams) |
| Juntar serviços do svchost | `HKLM\SYSTEM\CurrentControlSet\Control` `SvcHostSplitThresholdInKB` = RAM em KB | Só medindo: menos processos e um pouco menos de RAM, mas um serviço que trava derruba os vizinhos. Não fazer em PC de trabalho |
| Prioridade de primeiro plano | `PriorityControl` `Win32PrioritySeparation=0x26` | Ganho não medido; só com benchmark |
| Agendador multimídia (MMCSS) | `Multimedia\SystemProfile` `SystemResponsiveness`, `NetworkThrottlingIndex` | **Não**: "tweak de internet" sem ganho medido em hardware atual (ver `desempenho.md`) |
| Limite de economia de energia | `Power\PowerThrottling` `PowerThrottlingOff=1` | Oferecer só em desktop; em notebook gasta bateria |
| Suspensão seletiva de USB | plano de energia (`powercfg` USB selective suspend = 0) | Oferecer se houver periférico USB que desconecta |
| Efeitos visuais e menus | `VisualFXSetting`, `MenuShowDelay` | Cosmético; ganho só em máquina fraca |
| Busca na web no Iniciar, "Recomendados", anúncios no Configurações | `BingSearchEnabled=0`, `Start_IrisRecommendations=0`, `Policies\...\Explorer` `HideRecommendedSection=1` | Oferecer (tiram tráfego e processo do SearchHost) |
| Pausar atualizações por mais tempo | `WindowsUpdate\UX\Settings` `FlightSettingsMaxPauseDays` | **Não** sugerir: segurança |
| Teclas de aderência (Shift 5×) | `StickyKeys\Flags` etc. | Oferecer só em PC de jogo |
| Caminhos longos | `FileSystem` `LongPathsEnabled=1` | **Recomendar em PC de dev** (`node_modules` e repos fundos) |

## GPU (só com benchmark antes/depois; registro em `Class\{4d36e968-...}\000N`)
AMD: `EnableUlps=0` (só multi-GPU), desligar power gating e clock gating de vídeo, ASPM. NVIDIA: P-state dinâmico.
Intel: async flips, adaptive vsync. **Decisão:** não aplicar às cegas. Gating desligado esquenta a placa e o ganho é
de poucos por cento. Só com benchmark e a pedido. Personalização de jogos que entra na varredura do `desempenho.md`:
HAGS (`GraphicsDrivers` `HwSchMode=2`), otimizações de tela cheia, aceleração do mouse, Modo de Jogo.

## Limpeza de disco (completa a tabela do SKILL.md)
- **Cache de miniaturas** (`%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db`): automático; o Windows recria.
- **Lixeira**: perguntar (são arquivos do usuário); medir pelo `SHQueryRecycleBin`.
- **Prefetch**: **não limpar**. Ele reconstrói, e os programas abrem mais devagar até lá.

## O que ele faz e esta skill não copia
- **Pôr dezenas de serviços do Windows em Manual ou Desativado** ("ConfigureServices", marcado Risky por ele mesmo):
  ganho pequeno (ver `ram.md`: svchost < 1 GB no total) e quebra recursos (impressão, Bluetooth, VPN).
- **Plano de energia próprio** importado de um `.pow`: preferir o "Desempenho Máximo" do Windows (`desempenho.md`).
- **Remoção de bloatware por lista fixa**: aqui se mede o uso por conta antes (`debloat.md`), que é mais seguro.
- Ajustes cosméticos (barra de tarefas, modo escuro, ícones da área de trabalho, menu de contexto clássico): só se o
  usuário pedir.
