<p align="center">
  <img src="docs/banner.svg" alt="limpeza-windows: skill do Claude Code que limpa e otimiza o Windows sem quebrar nada" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img alt="Licença MIT" src="https://img.shields.io/badge/licen%C3%A7a-MIT-f5a524?style=flat-square"></a>
  <img alt="Windows 10 e 11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0f1319?style=flat-square">
  <img alt="Windows PowerShell 5.1" src="https://img.shields.io/badge/PowerShell-5.1-0f1319?style=flat-square">
  <img alt="Python 3.8+ só biblioteca padrão" src="https://img.shields.io/badge/Python-3.8%2B%20stdlib-0f1319?style=flat-square">
  <img alt="Skill do Claude Code" src="https://img.shields.io/badge/Claude%20Code-skill-f5a524?style=flat-square">
</p>

<p align="center"><a href="README.md">English</a> · <b>Português</b></p>

Uma skill do [Claude Code](https://claude.com/claude-code) que libera espaço em disco, reduz a RAM parada, enxuga a
inicialização, desliga a telemetria, confere drivers e ajusta jogos no Windows, **sem apagar o que você ainda usa e
com desfazer para toda mudança no sistema**.

A maioria dos "limpadores de PC" aplica uma lista fixa e torce. Esta skill trabalha como um técnico cuidadoso:
**medir → classificar → perguntar → apagar → conferir → relatar**. Cada regra saiu de uma limpeza real que deu errado
em algum ponto, e as [27 lições numeradas](references/licoes.md) contam exatamente o que aconteceu.

## O que ela faz

| Área | O que o Claude faz com a skill |
|---|---|
| 🧹 **Espaço em disco** | Mapeia o C: pelo **tamanho real alocado** (cache de nuvem esparso engana: 273 GB aparentes, 12 GB reais), ranqueia o que é grande, apaga o descartável comprovado e pergunta o resto |
| 🔄 **Depois de atualização de versão do Windows** | `Windows.old`, sobras do instalador, limpeza do repositório de componentes, e confere tudo o que a atualização religou |
| 👻 **Restos de programas desinstalados** | Cruza cada pasta de Program Files, ProgramData e AppData com programas instalados, apps da Store, serviços, processos e tarefas agendadas |
| 🚀 **Inicialização e serviços** | Lista *tudo* o que sobe com o Windows (inclusive a `Run` de 32 bits da HKLM, que a consulta WMI comum não mostra) e desliga do jeito do Gerenciador de Tarefas, para a atualização do app não religar |
| 🧠 **RAM alta parado** | Tags do pool do kernel, svchost agrupado, standby × uso real, e processos de desenvolvimento órfãos (vigias, servidores de dev, navegadores de teste) deixados por sessões de código |
| 🔒 **Telemetria e privacidade** | Diagnóstico do Windows, Copilot, Recall, busca na nuvem, conteúdo sugerido, Edge, VS Code, .NET, programa de experiência da AMD; Windows Update e Defender continuam ligados |
| 🎮 **Desempenho em jogos** | Varredura só de leitura, a armadilha do estacionamento de núcleos que deixou uma CPU só nos E-cores (−40%), XMP, VBS/HVCI, entrada de boot sem hypervisor, método de benchmark |
| 🔧 **Drivers** | Checagem periódica opcional nos sites do fabricante da placa-mãe (ASUS) e da GPU (AMD), com ordem segura de instalação |
| 💾 **Limpo enquanto trabalha** | Regras para as sessões de código apagarem as próprias sobras grandes e o disco do WSL não crescer para sempre |

## Como ela protege você

- **Tamanho real, não aparente.** Os tamanhos vêm do `GetCompressedFileSizeW`, então arquivo esparso e comprimido conta
  o que ocupa de verdade.
- **Nada em uso é apagado.** O `%TEMP%` só perde o que tem mais de 7 dias e nenhum processo vivo usa. Uma limpeza
  geral do temp já matou um resgate de disco de 5 dias: é a lição R1.
- **O que é pessoal se pergunta.** Downloads, jogos, VMs, `Windows.old`, hibernação e cache de nuvem viram uma lista
  numerada com tamanho e consequência, e você escolhe.
- **Toda mudança no sistema tem desfazer.** Registro, serviço e tarefa agendada passam por um módulo PowerShell que
  cria um **ponto de restauração** antes e grava o **valor anterior** de cada item num diário. O `desfazer.ps1` volta
  um lote, um item ou o último lote, e não sobrescreve o que mudou depois.
- **Respeita as outras contas do PC.** Mede o uso do app em cada perfil antes de remover com `-AllUsers` ou de ligar
  política para a máquina inteira.
- **Texto da internet é filtrado.** A checagem de drivers só passa para o Claude números de versão, datas e links
  `https` do fabricante.

## Instalar

Requisitos: Windows 10 ou 11, Windows PowerShell 5.1 (já vem no Windows), Python 3.8+ (só biblioteca padrão),
[Claude Code](https://claude.com/claude-code). Ajustes no sistema pedem PowerShell como administrador.

```powershell
git clone https://github.com/mop4r/claude-windows-cleanup "$HOME\.claude\skills\limpeza-windows"
```

Para atualizar: `git -C "$HOME\.claude\skills\limpeza-windows" pull`. O diário de desfazer (`estado\`) e a configuração
de drivers (`drivers.json`) ficam fora do git, então o pull nunca mexe neles.

## Usar

É só pedir ao Claude Code. A skill carrega sozinha quando o pedido combina:

```text
meu C: está quase cheio, o que dá para apagar?
o PC usa 12 GB de RAM sem fazer nada, descubra por quê
desligue a telemetria do Windows e o Copilot
quais programas sobem com o Windows? desligue os inúteis
acabei de atualizar para o 25H2, limpe o que a atualização deixou
confira as configurações de desempenho para jogos
```

### Os scripts sozinhos

Todo script funciona também sem o Claude:

| Script | O que faz |
|---|---|
| `python -I scripts/mapear_disco.py C:\ 4 saida.json` e depois `python -I scripts/mostrar.py saida.json 1:0.5 2:1.5 big` | Mapa do disco pelo tamanho real e ranking das maiores pastas e arquivos |
| `python -I scripts/tamanho_real.py <caminhos>` | Tamanho real alocado de pastas ou arquivos |
| `scripts/exportar_refs.ps1 refs.json` e depois `python -I scripts/mapear_pastas.py refs.json saida.tsv` | Marca cada pasta de programa como referenciada (`REF`) ou órfã (`---`) |
| `scripts/inicializacao.ps1 [-Tudo] [-Desligar '<Id>' [-Parar]]` | Lista tudo o que sobe com o Windows; desliga pelo Id, com ponto de restauração e desfazer |
| `scripts/telemetria.ps1 [-Listar] [-Simular] [-Extras Copilot,Recall,...]` | Desliga a telemetria (idempotente); 17 extras de privacidade e IA, um por um; `-Simular` mostra o que mudaria sem tocar em nada |
| `scripts/ajustes.ps1 [-Listar] [-Simular] [-Extras <nomes>]` | 20 ajustes opcionais: mostrar extensões, AutoPlay desligado, Update sem reiniciar com gente logada, driver só do fabricante, sem Insider, atraso de inicialização, inicialização rápida, Sensor de Armazenamento... |
| `scripts/indice-busca.ps1 [-Listar] [-Excluir <pasta>] [-Incluir <pasta>] [-Simular]` | Tira pastas (código, builds, node_modules) do índice de busca do Windows pela API COM, com desfazer; se autoconfere antes de qualquer escrita |
| `scripts/contas.ps1 [-Pacote <PackageFamilyName>]` | Lista as contas reais do PC e, em cada uma, se um app da Store já foi aberto |
| `scripts/deprovisionar.ps1 -Familia <PackageFamilyName>` | Depois de remover um app da Store de todas as contas, impede o Windows Update de reinstalar |
| `scripts/desfazer.ps1 [-Verificar] [-Lote <id> \| -Id <id> \| -Ultimo]` | Lista e desfaz as mudanças registradas; `-Verificar` diz quais uma atualização do Windows reverteu |
| `scripts/restauracao.ps1 -Descricao "..."` | Cria ponto de restauração, passando do limite de um por 24 h, e confere que ele existe |
| `scripts/orfaos.ps1` | Lista processos de dev e teste órfãos (`CERTEZA` = pode encerrar, `REVISAR` = conferir antes). Só leitura |
| `scripts/pool_tags.ps1` | Maiores tags do pool do kernel (paginado e não paginado), sem instalar o poolmon |
| `python -I scripts/teste_integridade.py <arquivo grande> [rodadas]` | Reproduz corrupção silenciosa (RAM ou CPU instável) calculando o hash do mesmo arquivo várias vezes |

Scripts PowerShell rodam com `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\<nome>.ps1`.

### Opcional: checagem periódica de drivers

1. Copie `drivers.exemplo.json` para `drivers.json` (mesma pasta) e troque pelo nome da sua placa
   (`(Get-CimInstance Win32_BaseBoard).Product`), a URL da API de drivers da ASUS e/ou a página de suporte da sua GPU
   AMD. O formato está em [references/drivers.md](references/drivers.md).
2. Teste: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\checar_drivers.ps1 -Forcar -Texto`
3. Acrescente um hook `SessionStart` no `~/.claude/settings.json` para o Claude avisar quando sair driver novo (roda no
   máximo uma vez a cada 30 dias e fica calado no resto do tempo). O JSON está no [README em inglês](README.md#optional-periodic-driver-check).

BIOS nunca se instala sozinho; a checagem só lembra de olhar.

## Testes

```powershell
Invoke-Pester -Path scripts\testes
```

Usa o Pester 3.4 que vem com o Windows. Os testes só escrevem em arquivos temporários, numa chave própria em `HKCU` e
numa tarefa agendada própria, todas apagadas no fim.

## Contribuir

Achou uma limpeza que quebrou algo, ou uma armadilha que a skill ainda não conhece? Abra uma issue ou um pull request
com uma lição nova em [references/licoes.md](references/licoes.md), no mesmo formato: a regra, o **porquê** (o que
aconteceu de verdade) e **como aplicar**. As lições só são acrescentadas, nunca renumeradas.

## Aviso

Isto muda configurações do sistema e apaga arquivos. Foi feito para perguntar antes e para desfazer, mas o uso é por
sua conta. Leia o que o Claude propõe antes de aceitar e tenha backup do que importa.

## Licença

[MIT](LICENSE)
