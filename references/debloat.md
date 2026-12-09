# Debloat de apps (Store/MSIX e OneDrive)

## Como medir o uso (por usuário)
`C:\Users\<u>\AppData\Local\Packages\<PackageFamilyName>`: contar os arquivos fora de `\AC\` e `\SystemAppData\` e
pegar a data do mais novo. **2 a 4 arquivos = nunca aberto** (só o que o registro do app cria; a data acompanha a
última atualização do Windows). Dezenas ou mais = usado. Medir em **todas** as contas (R11).
`scripts/contas.ps1 -Pacote <PackageFamilyName>` faz essa contagem em todas as contas reais (`ProfileList`, só `S-1-5-21-*`/`S-1-12-1-*`) e diz "nunca aberto".

## Apresentar ao usuário (perguntar antes)
Grupos: A) nunca aberto em nenhuma conta, sem efeito colateral; B) usado há muito tempo; C) nunca aberto mas é bom
manter.
Manter sempre: Ferramenta de Captura (Win+Shift+S), Paint, Calculadora, Bloco de Notas, Fotos, Terminal, codecs
(HEIF, HEVC, AV1, VP9, WebP, RAW, MPEG-2, AVC, WebMedia), Xbox Identity Provider e Gaming Services (login do Minecraft
e do Xbox), Game Bar (se a pessoa joga), Windows Sandbox, Store, App Installer (winget), pacotes de idioma,
SecHealthUI, painel do fabricante da GPU.

## Candidatos comuns (grupo A na maioria dos PCs)
Teams pessoal, Obter Ajuda, Clima, Mapas, Dev Home, Assistência Rápida, Gravador de Som, Alarmes, Notas Autoadesivas,
Bing Search, Edge Game Assist, Clipchamp, apps de streaming pré-instalados, Media Player antigo (ZuneMusic), Email e
Calendário. Mesmo assim, medir antes: em outra conta do PC ele pode estar em uso.

## Remover sem deixar voltar
- Por app: `Get-AppxPackage -Name <n>` → `Remove-AppxPackage -Package <full>` (`-AllUsers` só se nenhuma outra conta
  usa), e da imagem: `Get-AppxProvisionedPackage -Online | ? DisplayName -eq <n> | Remove-AppxProvisionedPackage -Online`.
  O erro "arquivo não encontrado" desse último aparece mesmo com sucesso: conferir com uma nova consulta.
- **Para não voltar no Windows Update:** depois de remover de **todas** as contas e da imagem, rodar
  `scripts/deprovisionar.ps1 -Familia <PackageFamilyName>[,...]` (`-Simular` antes). Ele cria a chave
  `AppxAllUserStore\Deprovisioned\<família>`, com ponto de restauração e desfazer, e recusa família ainda instalada em
  alguma conta. Removido só da conta atual (outra conta usa): **não** deprovisionar.
- Phone Link (`Microsoft.YourPhone`): remover sozinho, depois dos outros; junto com eles pode quebrar o Cross Device
  Experience Host.
- Apps sugeridos: `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent` `DisableWindowsConsumerFeatures=1`;
  `HKCU\...\ContentDeliveryManager` `SilentInstalledAppsEnabled`/`PreInstalledAppsEnabled`/`OemPreInstalledAppsEnabled`/`ContentDeliveryAllowed`/`FeatureManagementEnabled` = 0.
- `HKLM\...\Communications\ConfigureChatAutoInstall` e `Policies\Microsoft\Dsh` são protegidas (acesso negado até
  para o admin): remover o pacote em vez de usar a política.
- OneDrive (programa Win32): `OneDriveSetup.exe /uninstall`; apagar `%LOCALAPPDATA%\Microsoft\OneDrive` e
  `~\OneDrive` (antes, `find -type f` para garantir que não há arquivo do usuário); tirar o `OneDriveSetup` do `Run`
  de `S-1-5-19`, `S-1-5-20` e do `C:\Users\Default\NTUSER.DAT` (`reg load`/`unload`);
  `CLSID {018D5C66-4533-4307-9B53-224DE2ED1FE6}` `System.IsPinnedToNameSpaceTree=0` (HKCU) tira o OneDrive do
  Explorer. A política `DisableFileSyncNGSC` (HKLM) **só** se nenhuma conta usa OneDrive.
- Depois de atualização grande do Windows, conferir se algum app removido voltou e removê-lo de novo
  (`pos-atualizacao.md`); o que foi deprovisionado não deve voltar.
