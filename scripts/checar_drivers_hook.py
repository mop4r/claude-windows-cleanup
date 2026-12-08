"""Hook SessionStart (opcional): chama checar_drivers.ps1 e repassa o aviso ao Claude.

Repassa a saida do PowerShell (JSON de additionalContext ou nada). Nunca trava a abertura da conversa.
"""
import subprocess
import sys
from pathlib import Path

PS1 = Path(__file__).resolve().parent / "checar_drivers.ps1"


def main() -> int:
    try:
        r = subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", str(PS1)],
                           capture_output=True, text=True, timeout=110, check=False)  # erro do PowerShell nunca trava a sessao
    except (OSError, subprocess.TimeoutExpired) as e:
        print(f"checar_drivers_hook: {type(e).__name__}", file=sys.stderr)
        return 0
    saida = (r.stdout or "").strip()
    if saida.startswith("{"):
        print(saida[:20_000])
    return 0


if __name__ == "__main__":
    sys.exit(main())
