# Chrome pessoal do usuário (só com pedido explícito)

## Limpar o cache
- Pode apagar: `<perfil>\Cache`, `<perfil>\Code Cache`, `<perfil>\GPUCache`, e na raiz do `User Data`:
  `GrShaderCache`, `ShaderCache`, `GraphiteDawnCache`.
- Nunca: `Service Worker\*` (R5), `IndexedDB`, `Local Storage`, `Extensions`, `Sessions`.
- Perfis: `Default`, `Profile 1`... (os que têm `Preferences`). Perfil carregado = pasta travada; testar renomeando.

## Fechar e reabrir igual
1. Antes: anotar cada janela visível (`EnumWindows` com classe `Chrome_WidgetWin_1`, título e `GetWindowRect`) e o
   perfil de cada uma.
2. `taskkill /IM chrome.exe` sem `/F` não fecha. Encerrar a raiz com `taskkill /PID <raiz> /T /F`.
3. Limpar.
4. `chrome.exe --restore-last-session`. Aparece o balão "Restaurar páginas?": clicar em **Restaurar** (cada perfil
   restaura à parte).
5. Conferir a lista de janelas; reabrir o que faltar com `--profile-directory="<perfil>" --new-window <url>` e
   devolver a posição com `MoveWindow`.

## Diagnóstico de "página não carrega direito"
Comparar com um headless limpo (`chrome-headless-shell.exe --screenshot`, R10). Limpo ok + perfil quebrado = estado
do perfil (extensões/service workers). Rede: testar com o `curl.exe` do Windows (R9) e `Resolve-DnsName` (se a rede
usa um DNS próprio, como Pi-hole, conferir se ele está bloqueando o domínio).
