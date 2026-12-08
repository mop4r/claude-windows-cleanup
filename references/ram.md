# RAM alta "em idle"

## Medir (nesta ordem)
1. Total × disponível: `Win32_OperatingSystem` (`TotalVisibleMemorySize`, `FreePhysicalMemory`) e
   `Win32_PerfRawData_PerfOS_Memory` (contadores com nome em inglês, que funcionam em Windows de qualquer idioma;
   `Get-Counter '\Memory\...'` falha fora do inglês). Campos: `PoolPagedBytes`, `PoolNonpagedBytes`,
   `SystemCacheResidentBytes`, `ModifiedPageListBytes`, `Standby*`, `FreeAndZeroPageListBytes`, `CommittedBytes`.
2. Por programa: `Get-Process` agrupado por nome, somando `PrivateMemorySize64` (o que é dele) e `WorkingSet64`.
3. svchost: `Win32_Service` (Running) agrupado por `ProcessId` → quais serviços há em cada processo e quanto ocupam.
4. Kernel: `powershell -File scripts/pool_tags.ps1` (top tags paginado e não paginado, via
   `NtQuerySystemInformation(22)`; o poolmon não vem instalado).
5. Tempo ligado: `LastBootUpTime`. Vários dias ligado inflam os pools (`Toke`, `HalD`).

## Interpretar
| Parcela | Leitura |
|---|---|
| Standby e cache de arquivos | Não é desperdício: o Windows devolve na hora |
| Memória comprimida (`Memory Compression`) | Encolhe sozinha com menos programas abertos |
| svchost | Quase sempre < 1 GB privado no total; cortar serviço do Windows rende pouco e traz risco |
| Pools > 1,5 GB | Ver as tags: `HalD` (DMA; sobe com WSL/Hyper-V), `Toke` (tokens; acúmulo com o tempo ligado), `Vi5x` (vídeo, normal), `FMfn`/`MmSt`/`NtfF` (cache de nomes de arquivo; inflam depois de varrer o disco). Reiniciar zera |
| WSL (`vmmemWSL`) | Reserva RAM enquanto a distro roda; `wsl --shutdown` quando não for usar, ou limite em `.wslconfig` |

## Onde há corte de verdade
Programas de terceiros em segundo plano (ver `inicializacao.md`): launchers de jogos, software de periféricos e RGB,
painel da GPU, VPN, overlays. Apresentar uma tabela com programa, RAM, função e sugestão; o usuário escolhe.

## Sobras de sessões de desenvolvimento (olhar primeiro)
`powershell -NoProfile -File scripts/orfaos.ps1` lista os processos de dev/teste soltos (vigias `tail`/`grep` com o
pai morto, servidores de dev sem porta, navegadores de teste, e o resto em REVISAR). Num PC de desenvolvimento eram
~3,6 GB. Prevenção: quem lança um processo de fundo encerra pelo PID ao terminar, e todo `tail -f` em pipe leva
`--pid=$$` (no Windows, matar o `bash` deixa o `tail` vivo para sempre). Lições R17, R18 e R23 em `licoes.md`.
