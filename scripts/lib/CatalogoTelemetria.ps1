# Catalogo de extras de telemetria.ps1 (ASCII puro; carregado pelo script e pelos testes).
$build = [Environment]::OSVersion.Version.Build
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft'
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$autologger = 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger'
$syncGroups = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SettingSync\Groups'
$consent = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore'

[ordered]@{
  AutoLoggers = @{
    Condicao = { $true }; Motivo = ''
    Itens = @('DiagTrack-Listener', 'SQMLogger', 'AppModel', 'CloudExperienceHostOobe', 'DataMarket', 'Cellcore', 'LwtNetLog', 'WiFiSession' |
        ForEach-Object { @{ K = "$autologger\$_"; N = 'Start'; V = 0; SoSeExistir = $true } })
  }
  Copilot = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\WindowsCopilot"; N = 'TurnOffWindowsCopilot'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; V = 1 }
      @{ K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; N = 'ShowCopilotButton'; V = 0 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'RemoveMicrosoftCopilotApp'; V = 1 }
    )
  }
  Recall = @{
    Condicao = { $build -ge 26100 }; Motivo = 'so Windows 11 24H2+ (build 26100+)'
    Itens = @(
      @{ K = "$pol\Windows\WindowsAI"; N = 'DisableAIDataAnalysis'; V = 1 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'AllowRecallEnablement'; V = 0 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'TurnOffSavingSnapshots'; V = 1 }
      @{ K = "$pol\Windows\WindowsAI"; N = 'DisableClickToDo'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; V = 1 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableClickToDo'; V = 1 }
    )
  }
  BuscaNuvem = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\Windows Search"; N = 'AllowCortana'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'AllowCloudSearch'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'ConnectedSearchUseWeb'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'DisableWebSearch'; V = 1 }
      @{ K = "$pol\Windows\Windows Search"; N = 'EnableDynamicContentInWSB'; V = 0 }
      @{ K = "$pol\Windows\Windows Search"; N = 'AllowSearchToUseLocation'; V = 0 }
      @{ K = "$pol\Windows\Explorer"; N = 'DisableSearchBoxSuggestions'; V = 1 }
      @{ K = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; N = 'BingSearchEnabled'; V = 0 }
      @{ K = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; V = 1 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SearchSettings'; N = 'IsAADCloudSearchEnabled'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SearchSettings'; N = 'IsMSACloudSearchEnabled'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SearchSettings'; N = 'IsDeviceSearchHistoryEnabled'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SearchSettings'; N = 'IsDynamicSearchBoxEnabled'; V = 0 }
    )
  }
  OtimizacaoEntrega = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Windows\DeliveryOptimization"; N = 'DODownloadMode'; V = 0 })
  }
  ConteudoSugerido = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
      'SubscribedContent-353698Enabled', 'SystemPaneSuggestionsEnabled', 'SilentInstalledAppsEnabled' |
        ForEach-Object { @{ K = $cdm; N = $_; V = 0 } }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableCloudOptimizedContent'; V = 1 }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableSoftLanding'; V = 1 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N = 'AllowOnlineTips'; V = 0 }
    )
  }
  Spotlight = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableWindowsSpotlightFeatures'; V = 1 }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableWindowsSpotlightWindowsWelcomeExperience'; V = 1 }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableWindowsSpotlightOnActionCenter'; V = 1 }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableWindowsSpotlightOnSettings'; V = 1 }
      @{ K = "$pol\Windows\CloudContent"; N = 'DisableThirdPartySuggestions'; V = 1 }
      @{ K = $cdm; N = 'RotatingLockScreenEnabled'; V = 0 }
      @{ K = $cdm; N = 'RotatingLockScreenOverlayEnabled'; V = 0 }
      @{ K = $cdm; N = 'SubscribedContent-338387Enabled'; V = 0 }
      @{ K = $cdm; N = 'SubscribedContent-353694Enabled'; V = 0 }
      @{ K = $cdm; N = 'SubscribedContent-353696Enabled'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; N = '{2cc5ca98-6485-489a-920e-b3e88a6ccce3}'; V = 1 }
    )
  }
  IAApps = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKLM:\SOFTWARE\Policies\WindowsNotepad'; N = 'DisableAIFeatures'; V = 1 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableCocreator'; V = 1 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableImageCreator'; V = 1 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableGenerativeFill'; V = 1 }
    )
  }
  AgenteConfiguracoes = @{
    Condicao = { $build -ge 26100 }; Motivo = 'so Windows 11 24H2+ (build 26100+)'
    Itens = @(@{ K = "$pol\Windows\WindowsAI"; N = 'DisableSettingsAgent'; V = 1 })
  }
  AreaTransferenciaNuvem = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\System"; N = 'AllowCrossDeviceClipboard'; V = 0 }
      @{ K = "$pol\Windows\Messaging"; N = 'AllowMessageSync'; V = 0 }
    )
  }
  HistoricoAtividades = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Windows\System"; N = 'EnableActivityFeed'; V = 0 })
  }
  SincronizarConfiguracoes = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$pol\Windows\SettingSync"; N = 'DisableSettingSync'; V = 2 }
      @{ K = "$pol\Windows\SettingSync"; N = 'DisableSettingSyncUserOverride'; V = 1 }
      @{ K = "$pol\Windows\SettingSync"; N = 'DisableSyncOnPaidNetwork'; V = 1 }
      @{ K = "$pol\Windows\SettingSync"; N = 'DisableWindowsSettingSync'; V = 2 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SettingSync'; N = 'SyncPolicy'; V = 5 }
      'Personalization', 'BrowserSettings', 'Credentials', 'Accessibility', 'Windows' |
        ForEach-Object { @{ K = "$syncGroups\$_"; N = 'Enabled'; V = 0 } }
    )
  }
  Fala = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy'; N = 'HasAccepted'; V = 0 }
      @{ K = "$pol\Speech"; N = 'AllowSpeechModelUpdate'; V = 0 }
      @{ K = 'HKCU:\Control Panel\International\User Profile'; N = 'HttpAcceptLanguageOptOut'; V = 1 }
    )
  }
  CameraBloqueio = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Windows\Personalization"; N = 'NoLockScreenCamera'; V = 1 })
  }
  TelemetriaApps = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\SOFTWARE\Policies\Microsoft\office\16.0\common'; N = 'sendcustomerdata'; V = 0; SoSeExistirChave = 'HKCU:\SOFTWARE\Microsoft\Office' }
      @{ K = 'HKCU:\SOFTWARE\Policies\Microsoft\office\16.0\common'; N = 'qmenable'; V = 0; SoSeExistirChave = 'HKCU:\SOFTWARE\Microsoft\Office' }
      @{ K = 'HKCU:\SOFTWARE\Policies\Microsoft\office\common\clienttelemetry'; N = 'sendtelemetry'; V = 3; SoSeExistirChave = 'HKCU:\SOFTWARE\Microsoft\Office' }
      @{ K = 'HKCU:\SOFTWARE\NVIDIA Corporation\NVControlPanel2\Client'; N = 'OptInOrOutPreference'; V = 0; SoSeExistirChave = 'HKCU:\SOFTWARE\NVIDIA Corporation' }
      @{ K = "$pol\MRT"; N = 'DontReportInfectionInformation'; V = 1 }
    )
  }
  PermissoesApps = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$consent\appDiagnostics"; N = 'Value'; V = 'Deny'; T = 'String' }
      @{ K = "$consent\userAccountInformation"; N = 'Value'; V = 'Deny'; T = 'String' }
      @{ K = "$consent\generativeAI"; N = 'Value'; V = 'Deny'; T = 'String'; SoSeExistir = $true }
    )
  }
  Proximidade = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CDP'; N = 'NearShareChannelUserAuthzPolicy'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CDP'; N = 'CdpSessionUserAuthzPolicy'; V = 1 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CDP\SettingsPage'; N = 'BluetoothLastDisabledNearShare'; V = 0 }
    )
  }
}
