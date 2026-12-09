<p align="center">
  <img src="docs/banner.svg" alt="limpeza-windows: a Claude Code skill that cleans up and tunes Windows without breaking anything" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-f5a524?style=flat-square"></a>
  <img alt="Windows 10 and 11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0f1319?style=flat-square">
  <img alt="Windows PowerShell 5.1" src="https://img.shields.io/badge/PowerShell-5.1-0f1319?style=flat-square">
  <img alt="Python 3.8+ standard library only" src="https://img.shields.io/badge/Python-3.8%2B%20stdlib-0f1319?style=flat-square">
  <img alt="Claude Code skill" src="https://img.shields.io/badge/Claude%20Code-skill-f5a524?style=flat-square">
</p>

<p align="center"><b>English</b> · <a href="README.pt-BR.md">Português</a></p>

A [Claude Code](https://claude.com/claude-code) skill that frees disk space, cuts idle RAM, tames startup apps,
turns off telemetry, checks drivers and tunes games on Windows, **without deleting what you still need and with an
undo for every system change**.

Most "PC cleaner" scripts apply a fixed list and hope for the best. This skill works the way a careful technician
would: **measure → classify → ask → delete → verify → report**. Every rule in it came from a real cleanup that went
wrong at some point, and the [27 numbered lessons](references/licoes.md) say exactly what happened.

## What it does

| Area | What Claude does with the skill |
|---|---|
| 🧹 **Disk space** | Maps C: by **real allocated size** (sparse cloud caches lie: 273 GB apparent, 12 GB real), ranks what is big, deletes the provably disposable and asks about the rest |
| 🔄 **After a Windows feature update** | `Windows.old`, installer leftovers, component store cleanup, and re-checks everything the update turned back on |
| 👻 **Leftovers of uninstalled programs** | Cross-references every folder in Program Files, ProgramData and AppData with installed programs, Store apps, services, processes and scheduled tasks |
| 🚀 **Startup and services** | Lists *everything* that starts with Windows (including the 32-bit HKLM `Run` key that Task Manager's WMI view misses) and disables it the way Task Manager does, so app updates don't turn it back on |
| 🧠 **High RAM at idle** | Kernel pool tags, svchost grouping, standby vs. real use, and orphaned dev processes (watchers, dev servers, test browsers) left behind by coding sessions |
| 🔒 **Telemetry and privacy** | Windows diagnostic data, Copilot, Recall, cloud search, suggested content, Edge, VS Code, .NET, AMD's user experience program; Windows Update and Defender stay on |
| 🎮 **Gaming performance** | Read-only system scan, the core-parking trap that kept a CPU on its E-cores (−40%), XMP, VBS/HVCI, a boot entry without the hypervisor, benchmark method |
| 🔧 **Drivers** | Optional periodic check against the motherboard (ASUS) and GPU (AMD) vendor sites, with a safe install order |
| 💾 **Clean while you work** | Rules so coding sessions delete their own big leftovers and keep the WSL disk from growing forever |

## Safety model

- **Real size, not apparent size.** Sizes come from `GetCompressedFileSizeW`, so sparse and compressed files are
  counted for what they occupy.
- **Nothing in use gets deleted.** `%TEMP%` is cleaned only past 7 days and only when no live process references it.
  A blanket temp cleanup once killed a 5-day disk rescue; that is lesson R1.
- **Personal things are asked, not assumed.** Downloads, games, VMs, `Windows.old`, hibernation and cloud caches go
  into a numbered list with size and consequence, and you pick.
- **Every system change can be undone.** Registry values, services and scheduled tasks go through one PowerShell
  module that creates a **restore point** first and writes the **previous value** of each item to a journal.
  `desfazer.ps1` rolls back a batch, a single item or the last batch, and refuses to overwrite something that changed
  afterwards.
- **Multi-account aware.** It measures app usage in every user profile before `-AllUsers` removals or machine-wide
  policies.
- **Text from the internet is filtered.** The driver check only passes version numbers, dates and vendor `https`
  links into Claude's context.

## Install

Requirements: Windows 10 or 11, Windows PowerShell 5.1 (built in), Python 3.8+ (standard library only),
[Claude Code](https://claude.com/claude-code). System tweaks need an elevated (administrator) PowerShell.

```powershell
git clone https://github.com/mop4r/claude-windows-cleanup "$HOME\.claude\skills\limpeza-windows"
```

Update later with `git -C "$HOME\.claude\skills\limpeza-windows" pull`. Your undo journal (`estado\`) and driver
config (`drivers.json`) are ignored by git, so pulling never touches them.

## Use

Just ask Claude Code. The skill loads by itself when the request matches:

```text
my C: drive is almost full, what can I delete?
the PC uses 12 GB of RAM doing nothing, find out why
turn off Windows telemetry and Copilot
which programs start with Windows? disable the useless ones
I just updated to 25H2, clean up what the update left behind
check my game performance settings
```

> The skill's instructions are written in Brazilian Portuguese. Claude reads them fine and answers in the language you
> write in.

### Scripts on their own

Every script also works without Claude:

| Script | What it does |
|---|---|
| `python -I scripts/mapear_disco.py C:\ 4 out.json` then `python -I scripts/mostrar.py out.json 1:0.5 2:1.5 big` | Real-size map of a drive and ranking of the biggest folders and files |
| `python -I scripts/tamanho_real.py <paths>` | Real allocated size of folders or files |
| `scripts/exportar_refs.ps1 refs.json` then `python -I scripts/mapear_pastas.py refs.json out.tsv` | Marks every program folder as referenced (`REF`) or orphan (`---`) |
| `scripts/inicializacao.ps1 [-Tudo] [-Desligar '<Id>' [-Parar]]` | Lists everything that starts with Windows; disables by Id, with restore point and undo |
| `scripts/telemetria.ps1 [-Listar] [-Simular] [-Extras Copilot,Recall,...]` | Turns telemetry off (idempotent); 17 privacy and AI extras one by one; `-Simular` shows what would change without touching anything |
| `scripts/ajustes.ps1 [-Listar] [-Simular] [-Extras <names>]` | 20 opt-in tweaks: show extensions, AutoPlay off, no auto-restart while signed in, drivers only from the vendor, no Insider, startup delay, fast startup, Storage Sense... |
| `scripts/indice-busca.ps1 [-Listar] [-Excluir <folder>] [-Incluir <folder>] [-Simular]` | Excludes folders (code, builds, node_modules) from Windows Search through its COM API, with undo; self-checks before any write |
| `scripts/contas.ps1 [-Pacote <PackageFamilyName>]` | Lists the real user accounts and, per account, whether a Store app was ever opened |
| `scripts/deprovisionar.ps1 -Familia <PackageFamilyName>` | After removing a Store app from every account, keeps Windows Update from reinstalling it |
| `scripts/desfazer.ps1 [-Verificar] [-Lote <id> \| -Id <id> \| -Ultimo]` | Lists and undoes recorded system changes; `-Verificar` reports which ones a Windows update reverted |
| `scripts/restauracao.ps1 -Descricao "..."` | Creates a restore point, past the once-per-24-hours limit, and confirms it exists |
| `scripts/orfaos.ps1` | Lists orphaned dev and test processes (`CERTEZA` = safe to end, `REVISAR` = check first). Read-only |
| `scripts/pool_tags.ps1` | Top kernel pool tags (paged and non-paged), without installing poolmon |
| `python -I scripts/teste_integridade.py <big file> [rounds]` | Reproduces silent data corruption (unstable RAM or CPU) by hashing the same file repeatedly |

PowerShell scripts run as `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\<name>.ps1`.

Undo example:

```text
PS> scripts\desfazer.ps1
Lote                  Quando               Itens Desfeitos Falhas Ponto Descricao
20260105-213012-a1b2  2026-01-05 21:30:12     46         0      0    41 telemetria: base
PS> scripts\desfazer.ps1 -Lote 20260105-213012-a1b2
```

### Optional: periodic driver check

1. Copy `drivers.exemplo.json` to `drivers.json` (same folder) and fill in your board's `Product` name
   (`(Get-CimInstance Win32_BaseBoard).Product`), the ASUS driver API URL and/or the AMD support page of your GPU.
   The format is explained in [references/drivers.md](references/drivers.md).
2. Try it: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\checar_drivers.ps1 -Forcar -Texto`
3. Add a `SessionStart` hook to `~/.claude/settings.json` so Claude tells you when something new is out (it runs at
   most once every 30 days and stays silent otherwise):

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "python -I \"C:\\Users\\<you>\\.claude\\skills\\limpeza-windows\\scripts\\checar_drivers_hook.py\"",
            "timeout": 120
          }
        ]
      }
    ]
  }
}
```

BIOS is never installed automatically; the check only reminds you to look.

## Layout

```text
SKILL.md                  entry point: rules, workflow, what is automatic and what is asked
references/               one file per topic (disk, RAM, startup, telemetry, drivers, games, lessons...)
scripts/                  PowerShell and Python tools
scripts/lib/Ajustes.psm1  restore point + undo journal used by every system change
scripts/lib/Catalogo*.ps1 the opt-in extras of telemetria.ps1 and ajustes.ps1 (data only)
scripts/testes/           Pester tests
drivers.exemplo.json      example driver-check config
estado/<PC>/ajustes.jsonl undo journal (created on first change, not in git)
```

## Tests

```powershell
Invoke-Pester -Path scripts\testes
```

Uses the Pester 3.4 that ships with Windows. The tests write only to temporary files, a throwaway `HKCU` key and a throwaway scheduled task, all removed at the end.

## Contributing

Found a cleanup that broke something, or a trap this skill does not know yet? Open an issue or a pull request with a
new lesson in [references/licoes.md](references/licoes.md), in the same shape: the rule, **why** (what actually
happened), and **how to apply** it. Lessons are only appended, never renumbered.

## Disclaimer

This changes system settings and deletes files. It is built to ask first and to undo, but you run it at your own risk.
Read what Claude proposes before saying yes, and keep backups of what matters.

## License

[MIT](LICENSE)
