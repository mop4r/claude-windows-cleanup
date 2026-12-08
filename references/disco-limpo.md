# Disco limpo enquanto se trabalha (regra geral)

Vale para **toda sessão, em qualquer projeto**, não só quando o usuário pede limpeza. Motivo real: um C: foi de
116 GB para 1,9 GB livres em três semanas só com sobra de sessões de teste (imagens de disco, árvores de build,
modelos de treino, despejos), e nenhuma sessão apagou o que criou.

## As regras

D1. **Quem cria, apaga.** Todo arquivo grande que a sessão gera (imagem de disco, árvore de build, modelo, dump,
    cache baixado, ambiente virtual, cópia de trabalho) é apagado pela própria sessão **assim que deixa de ser
    usado**, sem esperar o fim do trabalho e sem esperar pedido. Versão final escolhida = apagar as tentativas na
    mesma hora (manter a final e, no máximo, a anterior como volta).
D2. **Antes do "pronto" e ao pausar**, a sessão lista o que criou de grande e diz, em uma linha, o que apagou e o
    que ficou (e por quê).
D3. **Arquivo grande nasce fora do C:.** Imagem de disco, dump, backup e artefato de build acima de ~1 GB vão para
    outro disco (ex.: `D:\backups\<assunto>\`, `D:\build\<assunto>\`), se houver. No C: só o que precisa estar lá.
D4. **Entregável já publicado não fica em cópia local.** Subiu para o servidor ou para uma release e conferiu o hash:
    apagar a cópia local. Backup que só existe aqui não se apaga: move para outro disco e confere o sha256.
D5. **Uma árvore por vez.** Antes de clonar ou extrair outra cópia de um código-fonte grande (kernel, SDK,
    firmware), apagar a anterior ou reaproveitar com `git worktree`/`git stash`; variantes de build ficam em
    pastas de saída pequenas (`saida-<nome>`), não em cópias da árvore inteira.
D6. **Temporário na pasta temporária da própria sessão**, nunca solto em `%TEMP%`, em `/tmp` do WSL ou em pastas de
    trabalho em segundo plano; o que for para `/tmp` do WSL é apagado no `finally` do próprio script (e conferir que
    sumiu).
D7. **Banco de teste não sobra.** Banco descartável que a sessão cria no banco local (cópias, `*_copia`, bancos de
    paridade) é apagado pela própria sessão ao terminar o teste (`drop database "<nome>" with (force)` no
    PostgreSQL). Órfão de outra sessão só sai se: (a) nenhuma conexão nele (`pg_stat_activity`); (b) nenhuma sessão
    ou pasta de trabalho aberta o usa; (c) não é banco de uso nem de suíte fixa (`*_test`). Dizer ao usuário quantos
    apagou. Com muitos bancos, nada de `pg_database_size` na lista inteira (com 130 bancos passou de 2 min); no Git
    Bash o `psql` fica mudo no pipe: saída para arquivo, `-w` e `PGCONNECT_TIMEOUT`.

## WSL (o disco dele incha e não encolhe)

O `ext4.vhdx` cresce quando se grava e **não devolve espaço ao Windows** quando se apaga. Por isso:

W1. Dentro do WSL valem D1 a D6 com mais rigor: nada de imagem ou árvore de teste parada em `~`, `/root` ou `/tmp`.
W2. Trabalho pesado de disco (imagem de cartão, rootfs, QEMU com disco grande) usa arquivo **esparso**
    (`truncate -s`, `qemu-img create`, `cp --sparse=always`) e, quando der, mora em `/mnt/d/...`.
W3. Medir como root, porque o usuário comum não enxerga `/root`:
    `wsl -u root -- du -xh --max-depth=2 / | sort -rh | head -15` e
    `wsl -u root -- find / -xdev -type f -mmin -150 -size +200M` (o que cresceu agora).
W4. **Compactar** quando o arquivo passar de ~10 GB do uso real (`df -h /` dentro do WSL contra o tamanho do
    `ext4.vhdx`): avisar quem usa o WSL, `wsl --shutdown`, e então `Optimize-VHD -Path <vhdx> -Mode Full`
    (administrador, precisa do Hyper-V) ou `diskpart` (`select vdisk file=...`, `attach vdisk readonly`,
    `compact vdisk`, `detach vdisk`). **Não ligar o modo esparso**: o `wsl --manage <distro> --set-sparse true`
    recusa ("desativado devido a possível corrupção de dados") e só aceita com `--allow-unsafe`; não forçar.
    Medido: `diskpart` levou o arquivo de 49,5 para 24,7 GB. O `wsl --shutdown` derruba servidores (MCP, bancos) que
    rodam no WSL: avisar.
W5. Nunca `wsl --shutdown` com build, QEMU, resgate de disco ou trabalho de outra sessão rodando.
W6. **Limpar o WSL ao fim de cada etapa, não só no fim do projeto.** Em duas semanas um vhdx foi de 24,7 para
    38,1 GB (21 GB de uso real) com árvore de kernel extraída ao lado do `.tar.xz`, staging, QEMU de teste e rootfs
    de 4 GB em `/root`. **Como aplicar:** terminou build, teste ou extração, apaga o que o próximo passo não usa
    (árvore extraída com o pacote guardado, rootfs/imagem de teste, logs e saídas antigas, `/tmp`), `apt-get clean`,
    `journalctl --vacuum-size=20M`; diz na resposta o tamanho do que ficou.

## Onde costuma sobrar (conferir ao terminar)

| Lugar | O que sobra |
|---|---|
| `~/<projeto>`, `/root/<projeto>`, `/tmp/tmp.*` no WSL | árvores de kernel, imagens de teste, saídas de build |
| `modelos/`, `hf/`, `.venv-*` de projetos de IA | modelos de tentativas, cache do Hugging Face, ambiente de treino |
| `*-dump`, `dist/` dentro dos repos | imagem de cartão ou firmware já publicada |
| `%TEMP%\wsl-crashes`, `%TEMP%\DiagOutputDir` | despejos de travamento (sempre descartáveis) |
| `%LOCALAPPDATA%\Temp\claude\<id>\<sessão>\scratchpad` | pastas temporárias de sessões do Claude já encerradas (R22b) |
| pasta de downloads de drivers | instalador de driver já instalado |

## Por quê e como aplicar

**Por quê:** o C: chegou a 1,9 GB livres no meio do trabalho de quatro sessões; builds e testes teriam parado. O que
ocupava: `ext4.vhdx` de 49 GB com 21 GB de uso real, 20 GB de modelos de tentativas, 22 GB de imagens de teste em
`/root`, 5 GB de despejos do WSL, instaladores já usados.
**Como aplicar:** ao criar algo grande, anotar o dono (esta sessão) e o momento em que morre; ao trocar de
tentativa, apagar a anterior; ao terminar, D2. Sessão que encontra sobra de **outra** sessão não apaga: avisa a
dona e conta ao usuário. Exceção: banco de teste órfão, que sai pela D7.
