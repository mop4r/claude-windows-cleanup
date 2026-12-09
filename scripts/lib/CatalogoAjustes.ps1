# Catalogo de extras de ajustes.ps1 (ASCII puro; carregado pelo script e pelos testes).
$pol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
$wu = "$pol\WindowsUpdate"

[ordered]@{
  ExtensoesOcultos = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; N = 'HideFileExt'; V = 0 }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; N = 'Hidden'; V = 1 }
    )
  }
  AutoPlay = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; N = 'DisableAutoplay'; V = 1 })
  }
  ReabrirSessao = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; N = 'DisableAutomaticRestartSignOn'; V = 1 })
  }
  AssistenciaRemota = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; N = 'fAllowToGetHelp'; V = 0 }
      @{ K = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; N = 'fAllowFullControl'; V = 0 }
    )
  }
  WebDesconhecida = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N = 'NoInternetOpenWith'; V = 1 })
  }
  AnonimoRede = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; N = 'RestrictAnonymous'; V = 1 })
  }
  TelaAzulLegivel = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'; N = 'DisplayParameters'; V = 1 })
  }
  UpdateSemReiniciar = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = "$wu\AU"; N = 'NoAutoRebootWithLoggedOnUsers'; V = 1 }
      @{ K = "$wu\AU"; N = 'AUPowerManagement'; V = 0 }
    )
  }
  UpdateAvisar = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$wu\AU"; N = 'AUOptions'; V = 2 })
  }
  DriverSoFabricante = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = $wu; N = 'ExcludeWUDriversInQualityUpdate'; V = 1 }
      @{ K = "$pol\DriverSearching"; N = 'SearchOrderConfig'; V = 0 }
      @{ K = "$pol\DriverSearching"; N = 'DriverUpdateWizardWuSearchEnabled'; V = 0 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; N = 'SearchOrderConfig'; V = 0 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; N = 'DontSearchWindowsUpdate'; V = 1 }
    )
  }
  SemInsider = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = $wu; N = 'ManagePreviewBuilds'; V = 1 }
      @{ K = $wu; N = 'ManagePreviewBuildsPolicyValue'; V = 0 }
      @{ K = "$pol\PreviewBuilds"; N = 'AllowBuildPreview'; V = 0 }
      @{ K = "$pol\PreviewBuilds"; N = 'EnableConfigFlighting'; V = 0 }
      @{ K = "$pol\PreviewBuilds"; N = 'EnableExperimentation'; V = 0 }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; N = 'HideMCTLink'; V = 1 }
    )
  }
  DevHomeOutlook = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate'; Op = 'ApagarChave' }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate'; Op = 'ApagarChave' }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate'; N = 'workCompleted'; V = 1; SoSeExistir = $true }
      @{ K = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate'; N = 'workCompleted'; V = 1; SoSeExistir = $true }
    )
  }
  AtrasoInicializacao = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; N = 'StartupDelayInMSec'; V = 0 })
  }
  IndexacaoEnergia = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SOFTWARE\Microsoft\Windows Search\Gather\Windows\SystemIndex'; N = 'RespectPowerModes'; V = 1; SoSeExistir = $true })
  }
  ManutencaoSemAcordar = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Task Scheduler\Maintenance"; N = 'WakeUp'; V = 0 })
  }
  InicializacaoRapida = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; N = 'HiberbootEnabled'; V = 0 })
  }
  MouseSemAceleracao = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\Control Panel\Mouse'; N = 'MouseSpeed'; V = '0'; T = 'String' }
      @{ K = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold1'; V = '0'; T = 'String' }
      @{ K = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold2'; V = '0'; T = 'String' }
    )
  }
  FecharAppTravado = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      @{ K = 'HKCU:\Control Panel\Desktop'; N = 'HungAppTimeout'; V = '2000'; T = 'String' }
      @{ K = 'HKCU:\Control Panel\Desktop'; N = 'WaitToKillAppTimeOut'; V = '2000'; T = 'String' }
    )
  }
  ArquivamentoApps = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(@{ K = "$pol\Appx"; N = 'AllowAutomaticAppArchiving'; V = 0 })
  }
  SensorArmazenamento = @{
    Condicao = { $true }; Motivo = ''
    Itens = @(
      '01', '1024', '04' | ForEach-Object { @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; N = $_; V = 1 } }
      @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; N = '2048'; V = 30 }
      '32', '02', '128', '08', '256' | ForEach-Object { @{ K = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; N = $_; V = 0 } }
    )
  }
}
