# Restos de programas e jogos desinstalados

## Método
1. `powershell -NoProfile -File scripts/exportar_refs.ps1 <refs.json>` exporta as referências: programas instalados
   (as 3 chaves `Uninstall`, com `DisplayName`, `InstallLocation`, `DisplayIcon` e `UninstallString`),
   `Get-AppxPackage`, serviços (`PathName`), processos (`ExecutablePath`) e tarefas agendadas.
2. `python -I scripts/mapear_pastas.py <refs.json> <saida.tsv>`: lista cada pasta de `Program Files`,
   `Program Files (x86)`, `ProgramData`, `AppData\{Local,Roaming,LocalLow}` e da home, com tamanho real, arquivo mais
   novo e marca `REF`/`---`.
3. Para cada `---`, decidir pelo conteúdo (`ls`), não só pelo nome. O casamento por nome falha para os dois lados.
4. Steam: pasta em `steamapps\common` sem `appmanifest_*.acf` correspondente é resto. Epic: comparar com
   `C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests\*.item`.
5. Atalhos e PATH: tirar as entradas que apontam para pastas inexistentes (`Test-Path` em cada item do PATH User e
   Machine).
6. Apresentar a lista ao usuário (pasta, tamanho real, última data, por que parece resto) e apagar só o confirmado.

## Nunca apagar (falsos "restos")
`inetpub` (a Microsoft avisa para não apagar), `PerfLogs`, `Reference Assemblies`, `Windows Kits`, `Microsoft SDKs`,
`USOShared`, `USOPrivate`, `WindowsHolographicDevices`, `regid.*`, `ssh`, `shimgen`, `boost_interprocess`,
`VulkanRT`, pastas vazias `AMD`/`ATI` (o driver recria), saves de jogos (`Saved Games`, `Roaming\<jogo>`) e
configurações de emuladores que ainda existem.

## Restos típicos (para reconhecer)
Editores e IDEs baseados em VS Code deixam `~\.<nome>` e `Roaming\<Nome>` depois de desinstalados; suítes 3D deixam
pastas do fabricante do renderizador e do instalador (InstallShield `{GUID}`); `.rustup` sem `.cargo` é órfão;
versões antigas de IDEs JetBrains ficam lado a lado com a instalada; jogos deixam logs e dumps em `LocalAppData`.
Se a pessoa já confirmou um resto e ele reapareceu, anotar aqui para apagar sem perguntar da próxima vez.
