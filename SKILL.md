---
name: limpeza-windows
description: Use when the user asks to free disk space on C:, improve game FPS or general performance, check or update drivers, disable telemetry, run benchmarks, clean temp/caches/update leftovers (including after a Windows feature update such as 24H2 or 25H2), remove leftovers of uninstalled programs or games, organize folders, investigate high RAM usage at idle, or stop programs from starting with Windows, on a Windows PC.
---

# Limpeza e otimização do Windows

## Visão geral
Limpar **só o que é comprovadamente descartável**, medir o ganho real de cada passo e nunca quebrar trabalho em
andamento. Cada regra aqui saiu de um erro real (ver `references/licoes.md`). Fluxo: **medir → classificar →
confirmar com o usuário o que é dele → apagar → conferir → relatar**.

## Regra geral: disco limpo enquanto se trabalha
Toda sessão apaga o que criou de grande assim que deixa de usar, põe arquivo grande fora do C: e mantém o WSL enxuto
e compactado. Regras D1 a D7 e W1 a W6 em `references/disco-limpo.md` (valem em qualquer projeto, mesmo sem pedido de
limpeza).

## Antes de apagar qualquer coisa (bloqueante)
1. **Outros processos e sessões do Claude:** conferir os processos (`wsl.exe`, `bash.exe`, `node`, `python`) cuja
   linha de comando cite `%TEMP%`. **Nunca** apagar `%TEMP%\claude\` nem nada que um processo vivo use. Uma limpeza de
   `%TEMP%` já matou um trabalho de 5 dias (R1).
2. **Nome de função PowerShell nunca coincide com alias** (`rm`, `del`, `cp`, `ls`...): o alias vence e, com
   `SilentlyContinue`, falha calado. Use `Apagar`. Todo passo imprime `apagado`/`FALHOU` e o GB liberado (R2).
3. **Tamanho real, não aparente:** cache de nuvem é esparso (273 GB aparentes = 12 GB reais). Medir com
   `python -I scripts/tamanho_real.py <pastas>` (R3).
4. **O PC pode ter outras contas:** `-AllUsers`, política em HKLM e tarefa agendada atingem todas. Medir o uso em cada
   conta antes (R11).
5. **Navegador pessoal só com pedido explícito.** Do cache do Chrome, apagar **só** `Cache`, `Code Cache` e
   `GPUCache`. Nunca `Service Worker\*`: as extensões MV3 quebram (ver `references/chrome.md`).

## Ajustes no sistema: sempre com ponto de restauração e desfazer
Mudança em registro, serviço, tarefa agendada ou inicialização passa pelo módulo `scripts/lib/Ajustes.psm1`, nunca por
`Set-ItemProperty`/`Set-Service` solto:
- **Ponto de restauração antes do lote** (`scripts/restauracao.ps1`, ou `New-PontoRestauracao`): passa pelo limite de
  1 por 24 h e confere que o ponto apareceu. `telemetria.ps1` e `inicializacao.ps1 -Desligar` já fazem sozinhos.
- **Cada item grava o valor de antes** em `estado/<PC>/ajustes.jsonl` (dentro da pasta da skill, fora do git).
  `scripts/desfazer.ps1` lista os lotes e volta um lote, um item (`-Id`) ou o último; não volta o que mudou depois
  (sai `MUDOU`, `-Forcar` para insistir). **`desfazer.ps1 -Verificar`** diz, sem mudar nada, o que ainda está
  aplicado e o que o Windows (ou alguém) reverteu; rodar de novo o script do lote reaplica.
- **Ajustes opcionais:** `scripts/telemetria.ps1` (privacidade e IA) e `scripts/ajustes.ps1` (segurança, Windows
  Update, energia, disco), os dois com `-Listar`, `-Simular` e `-Extras <nomes>`. Sempre `-Simular` antes e mostrar
  ao usuário; um extra por vez, escolhido por ele. Apps removidos que não podem voltar: `scripts/deprovisionar.ps1`
  (`debloat.md`).
- **Índice de busca:** `scripts/indice-busca.ps1 -Listar | -Excluir <pasta> | -Incluir <pasta> [-Simular]` (COM, com autoconferência só de leitura antes de qualquer escrita, inclusive no desfazer). **Contas reais e uso de app por conta:** `scripts/contas.ps1 [-Pacote <PFN>]`. **PC gerenciado** (domínio, Entra ID, MDM): `telemetria.ps1` e `ajustes.ps1` avisam e pulam política em `HKLM\...\Policies` (só com `-MesmoGerenciado`).
- **Inicialização: listar com `scripts/inicializacao.ps1`** (`-Tudo` mostra serviços e tarefas de terceiros) e
  desligar pela coluna Id: `-Desligar '<Id>'[,'<Id>'] [-Parar]`.
- Testes do módulo: `Invoke-Pester -Path scripts/testes` (Pester 3.4 que vem com o Windows).

## Roteiro
1. `Get-PSDrive C` e `python -I scripts/mapear_disco.py C:\ 4 <saida.json>`, depois `scripts/mostrar.py` para o
   ranking.
2. Classificar cada item grande na tabela abaixo.
3. Rodar o que é **automático**. Para o que é **perguntar**, mostrar uma lista numerada (o que é, tamanho,
   consequência) e esperar a escolha.
4. Restos de programas desinstalados: `references/restos-de-programas.md`.
5. Depois de uma atualização de versão do Windows: `references/pos-atualizacao.md`.
6. RAM alta: `references/ram.md`. Inicialização e serviços: `references/inicializacao.md`. Apps inúteis do Windows
   (debloat, OneDrive): `references/debloat.md`. FPS e benchmark: `references/desempenho.md`. Drivers (checagem
   mensal opcional e atualização): `references/drivers.md`. Telemetria: `references/telemetria.md`
   (`scripts/telemetria.ps1`, extras de privacidade e IA com `-Listar`/`-Extras`). Ajustes que ainda não estão nos
   scripts: `references/catalogo-ajustes.md` (comparação com o optimizerDuck) e `references/catalogo-atlas.md`
   (comparação com o Atlas OS: o que completar no `telemetria.ps1`, o que oferecer, o que nunca copiar e o método).
7. Conferir: GB livres antes/depois, nada vital quebrado (PATH, apps que o usuário usa), nenhum navegador de teste
   aberto (`scripts/orfaos.ps1`).
8. Erro novo ou armadilha descoberta: acrescentar uma regra `R<n>` em `references/licoes.md` (só acrescentar, nunca
   renumerar).

## Classificação
| Automático (descartável comprovado) | Perguntar antes |
|---|---|
| `%TEMP%` com mais de 7 dias **e** fora de uso; `C:\Windows\Temp` | Arquivos pessoais (Downloads, Documents, projetos) |
| `SoftwareDistribution\Download`, Delivery Optimization, `Panther`, WER, Minidump, CrashDumps | Jogos instalados, VMs, ISOs, imagens de disco |
| `DISM /Online /Cleanup-Image /StartComponentCleanup` | `Windows.old` (fim do rollback de 10 dias) |
| Caches de dev: npm, pip, gradle `caches`, `CachedExtensionVSIXs`, Playwright antigo | Hibernação (`powercfg /h off`); explicar: Win+L e suspender seguem iguais |
| Instaladores baixados por `*-updater`, patches antigos de launcher | Desinstalar programa ou mover projeto |
| Pastas de versões antigas de IDE (manter só a instalada) | Cache de nuvem com sync ativo (conferir upload pendente) |
| Restos **confirmados** de desinstalado (sem registro, serviço, processo nem atalho) | Repositório git de sincronização ou backup: nunca mexer sem o dono |

## Erros comuns
| Erro | Certo |
|---|---|
| Apagar %TEMP% inteiro "porque é temporário" | Só o antigo e sem dono vivo |
| Relatar o tamanho aparente | `tamanho_real.py` |
| `taskkill` sem `/F` para fechar o Chrome | Ver `references/chrome.md` |
| `Set-Service` em serviço de app da Store (MSIX) | Registro `Start=3` (ver `inicializacao.md`) |
| Mover pasta de extensão descompactada ou `.venv` | A extensão quebra; `.venv` vira `requirements-congelado.txt` antes |
| Apagar `inetpub` ou `PerfLogs` | São do Windows: manter |
| Listar `C:\` e `C:\Windows` com `Get-ChildItem` | Python (`mapear_disco.py`): o PowerShell já derrubou um PC com tela azul (R16b) |
