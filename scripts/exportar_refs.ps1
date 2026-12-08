# Exporta o que "usa" pastas no PC (programas instalados, apps da Store, servicos, processos, tarefas)
# para o mapear_pastas.py marcar cada pasta como REF ou ---.
# Uso: powershell -NoProfile -File exportar_refs.ps1 <saida.json>
param([Parameter(Mandatory)][string]$Saida)
$inst = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
  Where-Object DisplayName | ForEach-Object { "$($_.DisplayName)|$($_.Publisher)|$($_.InstallLocation)|$($_.DisplayIcon)|$($_.UninstallString)" }
$appx = Get-AppxPackage | ForEach-Object { "$($_.Name)|$($_.PublisherId)" }
$svc = Get-CimInstance Win32_Service | ForEach-Object { "$($_.Name)|$($_.PathName)" }
$proc = Get-CimInstance Win32_Process | Where-Object ExecutablePath | ForEach-Object { $_.ExecutablePath } | Sort-Object -Unique
$tasks = Get-ScheduledTask | ForEach-Object { $_.Actions.Execute } | Where-Object { $_ }
@{ inst = $inst; appx = $appx; svc = $svc; proc = $proc; tasks = $tasks } | ConvertTo-Json -Depth 3 | Out-File -Encoding utf8 $Saida
"referencias exportadas -> $Saida"
