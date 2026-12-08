# Desempenho em jogos e geral

## Preferências do usuário (perguntar uma vez e anotar aqui)
Antes de propor ajuste de jogo, combinar as preferências fixas e registrar nesta seção. Exemplos comuns:
- **Resolução nativa sempre?** Se sim, nada que reduza a resolução real: sem FSR, DLSS, XeSS, RSR nem "modo
  desempenho" que baixe a resolução.
- **FreeSync/G-Sync/VRR ligado ou desligado?** Jogo competitivo costuma preferir FPS máximo sem limitador.
- **Qual overlay?** (ex.: só MSI Afterburner + RivaTuner; overlay e gravação do driver e Xbox Game Bar fora.)
- **Não sugerir "tweaks" de internet** (HPET, timer resolution, Nagle, desligar serviços do Windows): ganho nulo ou
  negativo em hardware atual. Vale como padrão desta skill.

## Varredura (só leitura, tudo em uma chamada)
`Win32_Processor`, `Win32_BIOS`, microcódigo (`HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0`
`Update Revision`, os 4 bytes em little-endian), `Win32_PhysicalMemory` (`Speed` × `ConfiguredClockSpeed` = XMP/EXPO),
`Win32_VideoController` (resolução, `CurrentRefreshRate` × `MaxRefreshRate`), driver da GPU
(`HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0000`, `RadeonSoftwareVersion`
na AMD), `powercfg /getactivescheme` e o `CPMINCORES` do plano ativo (tem de ser 100%), `Win32_DeviceGuard`
(VBS/HVCI), `bcdedit /enum {current}` (hypervisorlaunchtype), recursos opcionais (WSL, VirtualMachinePlatform,
Sandbox, Hyper-V), GameDVR (HKCU), `Get-PhysicalDisk` e TRIM, exceções do Defender, `Get-PnpDevice` com status
diferente de OK (código 28 = sem driver) e o tempo ligado.

## Conferir sempre (toda varredura de desempenho, depois de atualização do Windows e de troca de plano)
- **Estacionamento de núcleos (R22):** `powercfg /query SCHEME_CURRENT SUB_PROCESSOR CPMINCORES` tem de estar em
  **100% (0x64)** na tomada. Num i9 híbrido estava em 4%, origem desconhecida, e o 7-Zip com todos os núcleos rodou
  **só nos E-cores** (P-cores de 0 a 17% de uso): 95 mil MIPS contra 157 mil corrigido (−40%), e o nome do plano
  ("Desempenho Máximo") parecia certo. Corrigir:
  `powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 100` + `powercfg /setactive SCHEME_CURRENT`.
  Provar com carga em todos os núcleos e o uso por CPU (`Win32_PerfFormattedData_Counters_ProcessorInformation`,
  `PercentProcessorUtility`): os P-cores têm de trabalhar.
- **Limite de clock proposital:** se o usuário limitou clock ou tensão (CPU instável, Intel 13ª/14ª geração com
  degradação), não "corrigir" isso para ganhar FPS.

## O que costuma valer a pena
| Item | Observação |
|---|---|
| XMP/EXPO ativo | RAM rodando abaixo da velocidade nominal é o ajuste mais comum esquecido |
| Plano "Desempenho Máximo" com `CPMINCORES` = 100% | Ver acima |
| HVCI desligada em PC de jogo | Custa de 3 a 10% (mais nos jogos que dependem da CPU); é um trade-off de segurança: perguntar |
| VBS ativa por causa do hypervisor (WSL2, Sandbox) | Opção sem perder o WSL: entrada de boot "Windows (jogos)" (abaixo) |
| Jogos no NVMe, TRIM ativo | `fsutil behavior query DisableDeleteNotify` = 0 |
| Software da GPU sem lixo em segundo plano | Na AMD, as tarefas `StartCN` e `StartDVR` e `HKCU\Software\AMD\DVR` `DvrEnabled=0` desligam o que roda à toa; a atualização do driver religa |
| Exceções do Defender para bibliotecas de jogos e caches de dev | Nunca excluir pasta com binários de terceiros que você não confia |

## Entrada de boot "Windows (jogos)" (sem hypervisor)
`bcdedit /copy {current} /d "Windows (jogos)"` devolve um GUID; `bcdedit /set {GUID} hypervisorlaunchtype off`;
`bcdedit /timeout 5`. Ao ligar, aparece o menu por 5 s; a entrada padrão segue com o WSL. Para conferir na entrada
de jogos: `Win32_DeviceGuard.VirtualizationBasedSecurityStatus` = 0. Desfazer: `bcdedit /delete {GUID}`.

## Benchmark
- **GPU, várias APIs:** GravityMark (grátis), em tela cheia, sem vsync, resolução nativa. Placas antigas (ex.:
  Polaris, nível 12_0) não rodam D3D12 nele (R12).
- **Jogo de verdade:** PresentMon (Intel, open source) grava os frametimes enquanto o usuário joga uma rota fixa (ex.:
  mapa de benchmark da Workshop). Comparar FPS médio e 1% low.
- **CPU:** benchmark do 7-Zip (`7za.exe b`, a versão x64; o `7zr.exe` é 32 bits e roda 1 thread, R12).
- Antes de medir: fechar overlays, mesmo tempo ligado, nada pesado em segundo plano. Benchmark ocupa a tela: combinar
  o horário com o usuário. Lançar destacado (`Start-Process -WindowStyle Hidden`) e acompanhar pelo log.

## Resultados (registrar cada rodada)
| Data | Configuração | DX11 médio / 1% low | Vulkan | OpenGL | 7-Zip (MIPS) |
|---|---|---|---|---|---|
| | | | | | |

## Overclock e afinação de GPU
- Só com benchmark antes e depois e com o usuário presente. Nenhum perfil com aplicar-no-boot (`[Startup]` no
  Afterburner) durante testes: um reinício volta ao padrão.
- **Não** desligar a lista de drivers vulneráveis da Microsoft para rodar ferramenta antiga de BIOS de vídeo (R13).
- Antes de atualizar Afterburner/RivaTuner: fechar o RTSS e conferir as DLLs depois (R14).
