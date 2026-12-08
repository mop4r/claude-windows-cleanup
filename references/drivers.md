# Drivers: checagem periódica (opcional) e atualização

## Checagem automática (opcional)
- **Configurar:** copiar `drivers.exemplo.json` (raiz da skill) para `drivers.json` e trocar pelos dados do PC. O
  `drivers.json` fica fora do git. Campos:
  - `placa`: o `Product` de `Get-CimInstance Win32_BaseBoard`. Em outro PC o script sai calado.
  - `diasEntreChecagens` (padrão 30).
  - `asus` (placa-mãe ASUS): `apiUrl` da API de drivers (ver abaixo), `paginaBios`, e `itens` com `nome`,
    `dispositivo` (regex do `DeviceName` em `Win32_PnPSignedDriver`), `grupo` (`LAN`, `Wireless`, `Bluetooth`, `Audio`,
    `Chipset`...) e `titulo` (regex do título do arquivo na ASUS). Para pacote que não aparece nos dispositivos (o
    Chipset INF), `instalada` fixa e `versaoNoTitulo: true`.
  - `amd` (GPU AMD): `pagina` de suporte da placa e `padraoArquivo` (regex com a versão no 1º grupo).
  - `lembretes`: até 5 linhas extras para o aviso (ex.: conferir o site da Intel).
  Placa de outro fabricante: deixar só `placa` e `lembretes`, ou só a seção `amd`.
- **Ligar no Claude Code:** hook `SessionStart` em `~/.claude/settings.json` chamando
  `python -I <skill>/scripts/checar_drivers_hook.py` (timeout 120). Ele sai calado se não houver `drivers.json`, se a
  placa for outra ou se a última checagem (`%LOCALAPPDATA%\claude-drivers\ultima-checagem.txt`) tiver menos dias que o
  configurado. Quando roda (alguns segundos), entrega ao Claude a lista de versões novas, e o Claude avisa o usuário
  em uma linha, mesmo numa conversa de outro assunto. Se uma fonte não responder, o carimbo não é gravado e ele tenta
  de novo na próxima sessão.
- **Rodar à mão:** `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/checar_drivers.ps1 -Forcar -Texto`.
- O que vem do site do fabricante só entra no aviso no formato esperado (versão numérica, data, link `https` do
  domínio do fabricante): é texto de fora e vai para o contexto do Claude.

## Fontes
| Driver | Fonte | Como ler |
|---|---|---|
| LAN, Wi-Fi, BT, áudio, Serial IO, ME, chipset (placa ASUS) | API da ASUS | `GET https://www.asus.com/support/api/product.asmx/GetPDDrivers?website=global&model=<modelo com %20>&pdhashedid=<id>&osid=52&cpu=&LevelTagId=0&siteID=www` com o `curl.exe` do Windows e User-Agent de navegador. `Result.Obj[]` = grupos, `Files[]` com `Title`, `Version`, `ReleaseDate` e `DownloadUrl.Global`. O `pdhashedid` sai do HTML da página de suporte da placa (regex `"pdhashedid":"..."`); `osid=52` = Windows 11 64 bits |
| Vídeo AMD | Página de suporte da placa na AMD | Regex do nome do instalador (ex.: `whql-amd-software-adrenalin-edition-<versão>-win11-<mês>-vega-polaris.exe`) → `https://drivers.amd.com/drivers/<arquivo>`. Placas antigas (Polaris/Vega) ficam num ramo separado: o ramo principal não as cobre |
| Chipset INF (Intel, costuma ser mais novo que o do fabricante da placa) | `https://www.intel.com/content/www/us/en/download/19347/chipset-inf-utility.html` | O HTML vem vazio no curl: abrir por navegador. O instalador fica em `https://downloadmirror.intel.com/<id>/SetupChipset.exe`; conferir o SHA256 publicado na página |
| BIOS | página de BIOS do fabricante | A API de BIOS da ASUS (`GetPDBIOS`) responde FAIL. **BIOS nunca se instala sozinho**: avisar o usuário (EZ Flash, risco de inutilizar a placa) |

## Como baixar e instalar (o que funcionou)
1. Baixar com `curl.exe -sSL -A "<UA de navegador>"` numa pasta de downloads de drivers (ASUS: `<nome>.zip` +
   `Expand-Archive`; a AMD exige `-e https://www.amd.com/` como Referer). Conferir: assinatura
   (`Get-AuthenticodeSignature` = Valid, do fabricante) ou SHA256 publicado.
2. Instalar por tipo:
   - **Pacotes de INF** (Serial IO, ME, Wi-Fi, BT, LAN): `pnputil /add-driver "<pasta>\*.inf" [/subdirs] /install`,
     que só aplica aos dispositivos que casam. Exemplos de INF: Wi-Fi Intel `UWD\Win64\Drivers\Netwtw08.INF`; BT Intel
     `HRP_AX201\ibtusb.inf`; ME `Consumer\MEI\win10\heci.inf`.
   - **Áudio Realtek**: `Setup.exe -s -f2"<log>"` na pasta extraída. **Não** usar o `SilentInstall.cmd`, que
     provisiona dois apps da Store para todos os usuários.
   - **Chipset Intel**: `SetupChipset.exe /exenoui /exelog "<log>" /qn /norestart` (Advanced Installer; `-s` dá
     "invalid command line").
   - **AMD Adrenalin**: extrair com `7za x` e rodar `Setup.exe -install -log "<log>"` (cerca de 2 min; a tela pisca).
     Depois: rodar `scripts/telemetria.ps1` (desliga o AUEP), desabilitar as tarefas `StartCN` e `StartDVR`,
     `HKCU\Software\AMD\DVR` `DvrEnabled=0`.
3. Ordem: os que não derrubam nada primeiro; **LAN** (a rede cai por segundos) e **vídeo** (a tela pisca) por último,
   avisando o usuário antes.
4. Conferir: `Get-CimInstance Win32_PnPSignedDriver` (versão nova), `Get-PnpDevice -PresentOnly | ? Status -ne OK`
   vazio, internet ok, tela na resolução e frequência de antes.
5. Registrar: se for o Chipset INF, atualizar `instalada` no `drivers.json` (o pacote não aparece nos dispositivos).
6. Se houver um benchmark de base, medir de novo (`desempenho.md`).
7. Dongle Bluetooth USB junto com o Bluetooth da placa costuma conflitar: deixar um só.
