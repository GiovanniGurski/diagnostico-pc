# Catálogo de comandos (Windows)

Comandos curados para **complementar** o `coleta-windows.ps1`. Ele já cobre o inventário base; use o catálogo quando o sintoma pedir algo a mais. Todos aqui são N0/N1 (somente-leitura), salvo menção.

## Sumário
1. Como escolher e adaptar comandos
2. Regras para comandos novos (inclusive os vindos de pesquisa)
3. Catálogo por componente
4. Padrões de consulta de eventos
5. Mascarar a saída

## 1. Como escolher e adaptar

- Parta do **sintoma e dos componentes reais** do usuário (do `relatorio-componentes.md`): `nvidia-smi` só se houver GPU NVIDIA; `smartctl` só se instalado; comandos de Wi-Fi só com adaptador Wi-Fi.
- Prefira **o script e este catálogo** a comandos montados na hora: foram pensados para serem lentos o suficiente, somente-leitura e independentes de idioma.
- Execute no PowerShell (ou `powershell -NoProfile -Command "..."` a partir do Bash). Redirecione saída longa para arquivo na pasta da sessão e leia só o necessário.
- Em Windows pt-BR **não filtre por texto de mensagem**: filtre por `ProviderName`, `Id` e `Level`. Nomes de contadores de desempenho também são traduzidos: use classes CIM `Win32_PerfFormattedData_*`.

## 2. Regras para comandos novos

Um comando que não está aqui nem no script só entra no `plano-comandos.md` se:

1. Estiver classificado (N0/N1/N2/N3) com justificativa de **uma linha** e de **onde veio** (`origem: catálogo | script | web | conhecimento próprio`).
2. For **somente-leitura** (N0/N1) ou tiver consentimento explícito (N2/N3).
3. Não tiver efeito colateral escondido: confira se grava arquivos (ok se for na pasta da sessão/temporária), se reinicia, se contata a internet, se exige admin.
4. Se `origem: web`, tratar como **não confiável** até ser verificado em fonte oficial (Microsoft Learn, fabricante).
5. Não incluir identificadores do usuário.

## 3. Catálogo por componente

Colunas: **N** = nível de risco; **Adm** = exige administrador para dados completos.

### Sistema / geral
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Resumo do sistema | `Get-CimInstance Win32_ComputerSystem, Win32_BIOS, Win32_BaseBoard, Win32_OperatingSystem` | N0 | não |
| Relatório completo de hardware/SW | `msinfo32 /report "<pasta>\msinfo.txt"` | N1 | não (demora) |
| Relatório DirectX/vídeo | `dxdiag /t "<pasta>\dxdiag.txt"` | N1 | não (abre brevemente) |
| Histórico de confiabilidade (GUI) | `perfmon /rel` | N0 | não (abre janela; peça ao usuário ver) |
| Atualizações recentes | `Get-HotFix \| Sort-Object InstalledOn -Descending \| Select-Object -First 15` | N0 | não |
| Integridade do Windows (verificar) | `DISM /Online /Cleanup-Image /CheckHealth` | N1 | **sim** |
| Integridade de arquivos (verificar) | `sfc /verifyonly` | N1 | **sim** (minutos) |
| Reparo do Windows | `sfc /scannow`, `DISM /RestoreHealth` | **N3** | sim |

### CPU / térmica / energia
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Clock atual vs máximo | `Get-CimInstance Win32_Processor \| Select-Object Name,CurrentClockSpeed,MaxClockSpeed,LoadPercentage` | N0 | não |
| Desempenho relativo (throttling) | `Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" \| Select-Object PercentProcessorPerformance,PercentProcessorTime` | N0 | não |
| Plano de energia | `powercfg /getactivescheme` | N0 | não |
| Relatório de energia (60 s) | `powercfg /energy /output "<pasta>\energy.html" /duration 60` | N1 | **sim** |
| Eventos de limite de CPU | Provider `Microsoft-Windows-Kernel-Processor-Power` (ver seção 4) | N0 | não |
| Temperaturas confiáveis | **HWiNFO64 (sensors-only)** - ferramenta de terceiros, usuário executa | N1 | — |
| WMI térmico (indicativo) | `Get-CimInstance -Namespace root/wmi MSAcpi_ThermalZoneTemperature` | N0 | às vezes |

### RAM
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Módulos, slots, velocidade | `Get-CimInstance Win32_PhysicalMemory \| Select-Object DeviceLocator,Capacity,Speed,ConfiguredClockSpeed,Manufacturer,PartNumber` | N0 | não |
| Pressão de memória | `Get-CimInstance Win32_OperatingSystem \| Select-Object TotalVisibleMemorySize,FreePhysicalMemory,TotalVirtualMemorySize,FreeVirtualMemory` | N0 | não |
| Resultado do `mdsched` anterior | Eventos provider `Microsoft-Windows-MemoryDiagnostics-Results` | N0 | não |
| Rodar o Diagnóstico de Memória | `mdsched.exe` | **N2** (reinicia o PC) | sim |

### GPU
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Adaptador, driver, data | `Get-CimInstance Win32_VideoController \| Select-Object Name,DriverVersion,DriverDate,Status` | N0 | não |
| NVIDIA: temp, potência, clock | `nvidia-smi --query-gpu=name,driver_version,temperature.gpu,power.draw,power.limit,clocks.gr,clocks.max.gr,pstate,utilization.gpu --format=csv` | N0 | não |
| Eventos de vídeo | Providers `Display`, `nvlddmkm`, `amdkmdag`, `amdwddmg` | N0 | não |
| Dumps de GPU | `Get-ChildItem C:\Windows\LiveKernelReports -Recurse -Filter *.dmp` (só listar) | N0 | às vezes |
| Reinstalar driver (DDU etc.) | - | **N3** | sim |

### Armazenamento
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Saúde dos discos | `Get-PhysicalDisk \| Select-Object FriendlyName,MediaType,BusType,HealthStatus,OperationalStatus,Size` | N0 | não |
| Desgaste, temperatura, erros | `Get-PhysicalDisk \| Get-StorageReliabilityCounter \| Select-Object Wear,Temperature,ReadErrorsTotal,WriteErrorsTotal,PowerOnHours` | N0 | **sim** |
| SMART completo | `smartctl --scan` e `smartctl -a <dispositivo>` (requer smartmontools instalado) | N1 | sim |
| Espaço livre | `Get-Volume \| Where-Object DriveLetter` | N0 | não |
| Volume marcado como "sujo" | `fsutil dirty query C:` | N0 | sim |
| Verificação do sistema de arquivos (só leitura) | `chkdsk C:` (sem `/f` `/r`) | N1 | sim (pode pedir agendar no boot: **não** aceitar sem consentimento) |
| Corrigir sistema de arquivos | `chkdsk /f /r` | **N3** | sim |
| Teste de superfície/escrita | ferramentas do fabricante | **N2** | — |

### Eventos e travamentos
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Ver seção 4 | `Get-WinEvent -FilterHashtable ...` | N0 | não (alguns logs sim) |
| Dumps de memória | Listar `C:\Windows\Minidump` e `C:\Windows\MEMORY.DMP` | N0 | **sim** |
| Analisar um dump | WinDbg `!analyze -v` ou BlueScreenView (terceiros) | N1 | — |
| Driver Verifier | `verifier` | **N3** (risco de loop de BSOD; último recurso) | sim |

### Rede
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Adaptadores, velocidade | `Get-NetAdapter -Physical \| Select-Object Name,InterfaceDescription,Status,LinkSpeed,DriverVersion` | N0 | não |
| Contadores de erro | `Get-NetAdapterStatistics` | N0 | não |
| Configuração (cuidado: mostra IP/MAC) | `ipconfig /all` (**mascare a saída** antes de gravar) | N0 | não |
| Perda ao gateway | `Test-Connection <gateway> -Count 20` (o script faz com `-TesteRede`) | N1 | não |
| Rota/latência | `pathping`, `tracert` (contatam a internet: avise) | N1 | não |
| Relatório Wi-Fi | `netsh wlan show wlanreport` (grava HTML; **mascare**) | N1 | sim |

### Periféricos / drivers
| Objetivo | Comando | N | Adm |
|---|---|---|---|
| Dispositivos com problema | `Get-PnpDevice -PresentOnly \| Where-Object Status -ne 'OK'` | N0 | não |
| Drivers instalados (datas) | `Get-CimInstance Win32_PnPSignedDriver \| Select-Object DeviceName,DriverVersion,DriverDate,Manufacturer` | N0 | não |
| Drivers carregados | `driverquery /v /fo csv` | N0 | não (lento) |

## 4. Padrões de consulta de eventos

Sempre `-FilterHashtable` com `ProviderName`/`Id`/`Level` e `StartTime` e **`-MaxEvents`** (log grande demora). Provider que não existe no PC **derruba a consulta inteira**: valide antes (o script já faz).

```powershell
# Desligamentos inesperados e bugchecks
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Power'; Id=41; StartTime=(Get-Date).AddDays(-14)} -MaxEvents 30
Get-WinEvent -FilterHashtable @{LogName='System'; Id=6008} -MaxEvents 30
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WER-SystemErrorReporting'; Id=1001} -MaxEvents 30

# Hardware (WHEA)
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WHEA-Logger'} -MaxEvents 50

# Armazenamento (erro/aviso/crítico)
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='disk','Ntfs','stornvme','storahci'; Level=1,2,3} -MaxEvents 50

# Falhas de aplicativos
Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName='Application Error','Application Hang'} -MaxEvents 100
```

Para ler parâmetros quando a mensagem vem vazia: `$_.Properties | ForEach-Object Value`. Para campos nomeados (ex.: `BugcheckCode`), converta com `[xml]$_.ToXml()` e leia `Event.EventData.Data`.

## 5. Mascarar a saída

Qualquer saída que for gravada na pasta da sessão ou citada em relatório deve passar pelo mesmo mascaramento do script: nome de usuário e do computador, MAC, IP, GUID e `C:\Users\<nome>`. Para saídas de comandos fora do script (ex.: `ipconfig /all`), faça o mascaramento antes de gravar ou use só os campos necessários.
