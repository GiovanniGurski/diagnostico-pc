<#
.SYNOPSIS
  Coleta SOMENTE-LEITURA de informacoes de hardware/SO para diagnostico de PC (Windows 10/11, PowerShell 5.1+).

.DESCRIPTION
  - Nada e instalado, alterado ou apagado. Nenhum teste de carga e executado.
  - Cada secao tem seu proprio try/catch: se uma falhar, as outras continuam e o erro vira dado.
  - Eventos sao filtrados por Provider + Event ID + Level (independe do idioma do Windows).
  - Redacao na origem: serial NAO e lido; MAC/IP/GUID/usuario/hostname sao mascarados no JSON final.
  - Saida: um arquivo JSON + um RESUMO curto no stdout (o JSON completo nao e impresso, para poupar contexto).

.PARAMETER Foco
  Secoes a coletar. Padrao: base. Valores: base, cpu, ram, gpu, disco, eventos, drivers, rede, termica, software, energia, tudo
  'base' = sistema, cpu, ram, gpu, disco, eventos, drivers, energia (rapido, N0).

.PARAMETER Dias
  Janela de eventos em dias (padrao 14).

.PARAMETER Saida
  Pasta de saida (padrao: pasta temporaria do usuario).

.PARAMETER Profundo
  Inclui verificacoes N1 mais lentas: DISM /CheckHealth e sfc /verifyonly (exigem admin). Somente leitura.

.PARAMETER TesteRede
  Inclui ping no gateway local (N1). Nao contata a internet.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File coleta-windows.ps1 -Foco base,rede -Dias 30
#>
[CmdletBinding()]
param(
    [string[]]$Foco = @('base'),
    [int]$Dias = 14,
    [string]$Saida = (Join-Path $env:TEMP 'diagnostico-pc'),
    [switch]$Profundo,
    [switch]$TesteRede
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$ScriptVersion = '1.0.0'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

# ---------- escolha de secoes ----------
$todas = 'sistema','cpu','ram','gpu','disco','eventos','drivers','rede','termica','software','energia'
$baseSet = 'sistema','cpu','ram','gpu','disco','eventos','drivers','energia'
$sel = New-Object System.Collections.Generic.HashSet[string]
# aceita -Foco a,b  e  -Foco "a,b"  (com -File, a virgula chega como texto unico)
foreach ($f in @($Foco | ForEach-Object { $_ -split '[,;\s]+' } | Where-Object { $_ })) {
    switch ($f.ToLower()) {
        'tudo' { $todas | ForEach-Object { [void]$sel.Add($_) } }
        'base' { $baseSet | ForEach-Object { [void]$sel.Add($_) } }
        default { if ($todas -contains $f.ToLower()) { [void]$sel.Add($f.ToLower()) } else { Write-Warning "Foco desconhecido ignorado: $f" } }
    }
}
[void]$sel.Add('sistema')   # sempre

# ---------- utilidades ----------
$IsAdmin = $false
try { $IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) } catch {}

$rxMac  = '(?i)\b[0-9a-f]{2}([:-])[0-9a-f]{2}(\1[0-9a-f]{2}){4}\b'
$rxGuid = '(?i)\{?\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b\}?'
$rxIPv4 = '(?<![\d.])(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?![\d.])'
$rxUserPath = '(?i)([A-Z]:\\+Users\\+)[^\\"\s]+'

function Protect-Text([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return $s }
    foreach ($pair in @(@($env:COMPUTERNAME,'<HOST>'), @($env:USERNAME,'<USER>'))) {
        $v = $pair[0]
        if ($v -and $v.Length -ge 3) { $s = [regex]::Replace($s, [regex]::Escape($v), $pair[1], 'IgnoreCase') }
    }
    $s = [regex]::Replace($s, $rxUserPath, '${1}<USER>')
    $s = [regex]::Replace($s, $rxMac, '<MAC>')
    $s = [regex]::Replace($s, $rxGuid, '<GUID>')
    $s = [regex]::Replace($s, $rxIPv4, '<IP>')
    return $s
}

function Short([string]$s, [int]$n = 220) {
    if ($null -eq $s) { return $null }
    $s = ($s -replace '\s+', ' ').Trim()
    $s = Protect-Text $s
    if ($s.Length -gt $n) { return $s.Substring(0, $n) + '...' }
    return $s
}

$report = [ordered]@{
    meta = [ordered]@{
        script_version = $ScriptVersion
        gerado_em      = (Get-Date).ToString('o')
        janela_dias    = $Dias
        foco           = @($sel)
        e_admin        = $IsAdmin
        powershell     = $PSVersionTable.PSVersion.ToString()
        idioma         = (Get-Culture).Name
        nota_redacao   = 'serial nao coletado; MAC/IP/GUID/usuario/host mascarados'
    }
    secoes = [ordered]@{}
    erros  = New-Object System.Collections.ArrayList
}

function Invoke-Secao([string]$nome, [scriptblock]$bloco) {
    if (-not $sel.Contains($nome)) { return }
    $t = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $dados = & $bloco
        $report.secoes[$nome] = [ordered]@{ status = 'ok'; segundos = [math]::Round($t.Elapsed.TotalSeconds, 1); dados = $dados }
    } catch {
        $msg = Short $_.Exception.Message 300
        $report.secoes[$nome] = [ordered]@{ status = 'erro'; segundos = [math]::Round($t.Elapsed.TotalSeconds, 1); erro = $msg }
        [void]$report.erros.Add("${nome}: $msg")
    }
}

# Executa uma sub-coleta; se falhar registra em erros e devolve $null (nao derruba a secao inteira)
function Try-Get([string]$rotulo, [scriptblock]$bloco) {
    $ErrorActionPreference = 'Stop'   # erros nao terminantes viram excecao e nao poluem o console
    try { return (& $bloco) } catch {
        if ($_.FullyQualifiedErrorId -like '*NoMatchingEventsFound*') { return @() }
        [void]$report.erros.Add("${rotulo}: " + (Short $_.Exception.Message 250))
        return $null
    }
}

# Provider inexistente no PC faz o Get-WinEvent falhar inteiro: filtra a lista pelos registrados.
$script:ProvRegistrados = $null
function Get-ProviderValido([string[]]$nomes) {
    if ($null -eq $script:ProvRegistrados) {
        $script:ProvRegistrados = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        try { [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession.GetProviderNames() | ForEach-Object { [void]$script:ProvRegistrados.Add($_) } } catch {}
    }
    @($nomes | Where-Object { $script:ProvRegistrados.Count -eq 0 -or $script:ProvRegistrados.Contains($_) })
}

function Get-EventosResumo($filtro, [int]$max = 400, [int]$amostras = 3) {
    if ($filtro.ContainsKey('ProviderName')) {
        $validos = Get-ProviderValido @($filtro.ProviderName)
        if ($validos.Count -eq 0) { return @() }
        $filtro = $filtro.Clone(); $filtro.ProviderName = $validos
    }
    # Agrupa por Provider+Id; guarda contagem, primeira/ultima ocorrencia e poucas mensagens.
    $evs = @()
    try { $evs = @(Get-WinEvent -FilterHashtable $filtro -MaxEvents $max -ErrorAction Stop) }
    catch {
        if ($_.FullyQualifiedErrorId -like '*NoMatchingEventsFound*') { return @() }
        throw
    }
    $evs | Group-Object ProviderName, Id | ForEach-Object {
        $g = $_.Group
        [ordered]@{
            provider  = $g[0].ProviderName
            id        = $g[0].Id
            nivel     = $g[0].LevelDisplayName
            contagem  = $g.Count
            primeiro  = ($g | Sort-Object TimeCreated | Select-Object -First 1).TimeCreated.ToString('s')
            ultimo    = ($g | Sort-Object TimeCreated | Select-Object -Last 1).TimeCreated.ToString('s')
            # mensagem vazia (provider sem texto registrado): usa os parametros crus do evento
            mensagens = @($g | Select-Object -First $amostras | ForEach-Object { $m = $_.Message; if ([string]::IsNullOrWhiteSpace($m)) { $m = 'params: ' + ((@($_.Properties | ForEach-Object { "$($_.Value)" })) -join ' | ') }; Short $m })
        }
    } | Sort-Object { $_.contagem } -Descending
}

$inicio = (Get-Date).AddDays(-$Dias)

# =====================================================================
# SISTEMA
# =====================================================================
Invoke-Secao 'sistema' {
    $os   = Get-CimInstance Win32_OperatingSystem
    $cs   = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $bb   = Try-Get 'baseboard' { Get-CimInstance Win32_BaseBoard }
    $boot = $os.LastBootUpTime
    $hib  = Try-Get 'fast_startup' { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction Stop).HiberbootEnabled }
    [ordered]@{
        so              = $os.Caption
        versao          = $os.Version
        build           = $os.BuildNumber
        arquitetura     = $os.OSArchitecture
        instalado_em    = if ($os.InstallDate) { $os.InstallDate.ToString('yyyy-MM-dd') } else { $null }
        ultimo_boot     = if ($boot) { $boot.ToString('s') } else { $null }
        uptime_dias     = if ($boot) { [math]::Round(((Get-Date) - $boot).TotalDays, 1) } else { $null }
        inicializacao_rapida = $hib
        fabricante      = $cs.Manufacturer
        modelo          = $cs.Model
        tipo            = switch ($cs.PCSystemType) { 1 {'desktop'} 2 {'notebook'} 3 {'workstation'} 4 {'servidor'} 8 {'tablet/2-em-1'} default { "desconhecido($($cs.PCSystemType))" } }
        placa_mae       = if ($bb) { "$($bb.Manufacturer) $($bb.Product)" } else { $null }
        bios_versao     = $bios.SMBIOSBIOSVersion
        bios_data       = if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('yyyy-MM-dd') } else { $null }
        ram_total_gb    = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        modo_boot       = Try-Get 'secureboot' { if (Confirm-SecureBootUEFI -ErrorAction Stop) { 'UEFI, SecureBoot ligado' } else { 'UEFI, SecureBoot desligado' } }
    }
}

# =====================================================================
# CPU
# =====================================================================
Invoke-Secao 'cpu' {
    $p = @(Get-CimInstance Win32_Processor)
    # Contadores via CIM (Win32_PerfFormattedData_*): nomes de Get-Counter sao localizados e quebram fora do en-US.
    $amostra = Try-Get 'cpu_amostra' {
        $vals = @(1..3 | ForEach-Object {
            $v = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
            Start-Sleep -Seconds 1
            [int]$v
        })
        [ordered]@{ carga_pct_amostras = $vals; media = [math]::Round(($vals | Measure-Object -Average).Average, 1) }
    }
    $perf = Try-Get 'cpu_perf' {
        [int](Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop).PercentProcessorPerformance
    }
    $topo = Try-Get 'cpu_top' {
        Get-Process | Where-Object { $_.CPU } | Sort-Object CPU -Descending | Select-Object -First 8 |
            ForEach-Object { [ordered]@{ nome = $_.ProcessName; cpu_s_acumulado = [math]::Round($_.CPU, 0); mem_mb = [math]::Round($_.WorkingSet64 / 1MB, 0) } }
    }
    [ordered]@{
        processadores = @($p | ForEach-Object {
            [ordered]@{
                nome = ($_.Name -replace '\s+', ' ').Trim()
                nucleos = $_.NumberOfCores; threads = $_.NumberOfLogicalProcessors
                clock_max_mhz = $_.MaxClockSpeed; clock_atual_mhz = $_.CurrentClockSpeed
                soquete = $_.SocketDesignation
            } })
        amostra_carga = $amostra
        desempenho_relativo_pct = $perf    # <100 em carga alta pode indicar throttling/limite de energia
        top_processos = $topo
    }
}

# =====================================================================
# RAM
# =====================================================================
Invoke-Secao 'ram' {
    $os = Get-CimInstance Win32_OperatingSystem
    $mods = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object {
        [ordered]@{
            slot = $_.DeviceLocator; banco = $_.BankLabel
            capacidade_gb = [math]::Round($_.Capacity / 1GB, 1)
            velocidade_mhz = $_.Speed; configurada_mhz = $_.ConfiguredClockSpeed
            fabricante = ($_.Manufacturer -replace '\s+', ' ').Trim()
            part_number = ($_.PartNumber -replace '\s+', ' ').Trim()
            tipo_smbios = $_.SMBIOSMemoryType
        } })
    $pf = Try-Get 'pagefile' { @(Get-CimInstance Win32_PageFileUsage | ForEach-Object { [ordered]@{ tamanho_mb = $_.AllocatedBaseSize; uso_mb = $_.CurrentUsage; pico_mb = $_.PeakUsage } }) }
    $totalMB = [math]::Round($os.TotalVisibleMemorySize / 1024)
    $livreMB = [math]::Round($os.FreePhysicalMemory / 1024)
    $commitLimMB = [math]::Round($os.TotalVirtualMemorySize / 1024)
    $commitLivreMB = [math]::Round($os.FreeVirtualMemory / 1024)
    [ordered]@{
        modulos = $mods
        total_mb = $totalMB; livre_mb = $livreMB
        uso_pct = [math]::Round((1 - $livreMB / $totalMB) * 100, 1)
        commit_usado_pct = [math]::Round((1 - $commitLivreMB / $commitLimMB) * 100, 1)   # sinal real de falta de memoria
        pagefile = $pf
        rodando_abaixo_do_nominal = ($mods | Where-Object { $_.velocidade_mhz -and $_.configurada_mhz -and $_.configurada_mhz -lt $_.velocidade_mhz }).Count -gt 0
        resultado_mdsched = Try-Get 'mdsched_log' {
            @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results' } -MaxEvents 3 -ErrorAction Stop |
                ForEach-Object { [ordered]@{ quando = $_.TimeCreated.ToString('s'); id = $_.Id; mensagem = Short $_.Message 300 } })
        }
    }
}

# =====================================================================
# GPU
# =====================================================================
Invoke-Secao 'gpu' {
    $gpus = @(Get-CimInstance Win32_VideoController | ForEach-Object {
        [ordered]@{
            nome = $_.Name; driver_versao = $_.DriverVersion
            driver_data = if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { $null }
            status = $_.Status; resolucao = "$($_.CurrentHorizontalResolution)x$($_.CurrentVerticalResolution)@$($_.CurrentRefreshRate)Hz"
            # AdapterRAM e uint32 (satura em 4 GB): nao e confiavel para GPUs modernas
        } })
    $nv = $null
    $nvExe = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($nvExe) {
        $nv = Try-Get 'nvidia-smi' {
            $o = & $nvExe.Source '--query-gpu=name,driver_version,temperature.gpu,power.draw,power.limit,clocks.gr,clocks.max.gr,pstate,memory.used,memory.total,utilization.gpu' '--format=csv,noheader' 2>&1
            @($o | ForEach-Object { Short "$_" 300 })
        }
    }
    [ordered]@{ adaptadores = $gpus; nvidia_smi = $nv }
}

# =====================================================================
# DISCO
# =====================================================================
Invoke-Secao 'disco' {
    $fis = Try-Get 'physicaldisk' {
        @(Get-PhysicalDisk | ForEach-Object {
            $d = $_
            $rel = Try-Get 'reliability' { $d | Get-StorageReliabilityCounter -ErrorAction Stop }
            [ordered]@{
                modelo = ($d.FriendlyName -replace '\s+', ' ').Trim(); tipo = "$($d.MediaType)"; barramento = "$($d.BusType)"
                tamanho_gb = [math]::Round($d.Size / 1GB, 0)
                saude = "$($d.HealthStatus)"; operacional = "$($d.OperationalStatus)"
                desgaste_pct = if ($rel) { $rel.Wear } else { $null }
                temperatura_c = if ($rel) { $rel.Temperature } else { $null }
                temperatura_max_c = if ($rel) { $rel.TemperatureMax } else { $null }
                horas_ligado = if ($rel) { $rel.PowerOnHours } else { $null }
                erros_leitura_total = if ($rel) { $rel.ReadErrorsTotal } else { $null }
                erros_escrita_total = if ($rel) { $rel.WriteErrorsTotal } else { $null }
                erros_leitura_corrigidos = if ($rel) { $rel.ReadErrorsCorrected } else { $null }
                confiabilidade_disponivel = [bool]$rel   # normalmente exige admin
            } })
    }
    $vols = Try-Get 'volumes' {
        @(Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | ForEach-Object {
            [ordered]@{
                unidade = "$($_.DriveLetter):"; sistema_arquivos = $_.FileSystem
                total_gb = [math]::Round($_.Size / 1GB, 1); livre_gb = [math]::Round($_.SizeRemaining / 1GB, 1)
                livre_pct = if ($_.Size) { [math]::Round($_.SizeRemaining / $_.Size * 100, 1) } else { $null }
                saude = "$($_.HealthStatus)"
            } })
    }
    $smartWmi = $null
    if ($IsAdmin) {
        $smartWmi = Try-Get 'smart_wmi' { @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop | ForEach-Object { [ordered]@{ previsao_falha = $_.PredictFailure } }) }
    }
    $smartctl = $null
    $sc = Get-Command smartctl -ErrorAction SilentlyContinue
    if ($sc) {
        $smartctl = Try-Get 'smartctl' {
            $scan = @(& $sc.Source --scan 2>&1)
            $scan | ForEach-Object { $dev = ("$_" -split '\s+')[0]; if ($dev) { [ordered]@{ dispositivo = $dev; saida = @(& $sc.Source -H -A $dev 2>&1 | Select-Object -First 60 | ForEach-Object { Short "$_" 160 }) } } }
        }
    }
    [ordered]@{ discos_fisicos = $fis; volumes = $vols; smart_wmi = $smartWmi; smartctl = $smartctl; aviso = if (-not $IsAdmin) { 'Sem admin: contadores de confiabilidade e SMART podem estar vazios.' } else { $null } }
}

# =====================================================================
# EVENTOS (por provider/ID/nivel: independe de idioma)
# =====================================================================
Invoke-Secao 'eventos' {
    $r = [ordered]@{}

    # Desligamentos inesperados e bugchecks
    $r.kernel_power_41 = Try-Get 'ev41' {
        $x = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $inicio } -MaxEvents 30 -ErrorAction Stop)
        @($x | ForEach-Object {
            $xml = [xml]$_.ToXml()
            $d = @{}; foreach ($n in $xml.Event.EventData.Data) { $d[$n.Name] = $n.'#text' }
            $bc = $null; try { $bc = [int64]$d['BugcheckCode'] } catch {}
            [ordered]@{ quando = $_.TimeCreated.ToString('s'); bugcheck_hex = if ($null -ne $bc) { '0x{0:x}' -f $bc } else { $null }; botao_poder_ts = $d['PowerButtonTimestamp'] }
        })
    }
    if ($null -eq $r.kernel_power_41) { $r.kernel_power_41 = @() }

    $r.desligamento_inesperado_6008 = Try-Get 'ev6008' { @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 6008; StartTime = $inicio } -MaxEvents 30 -ErrorAction Stop | ForEach-Object { $_.TimeCreated.ToString('s') }) }

    $r.bugchecks_1001 = Try-Get 'ev1001' {
        @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $inicio } -MaxEvents 30 -ErrorAction Stop | ForEach-Object {
            $codes = [regex]::Matches($_.Message, '0x[0-9a-fA-F]{8}') | ForEach-Object { $_.Value.ToLower() } | Select-Object -First 5
            [ordered]@{ quando = $_.TimeCreated.ToString('s'); codigos = @($codes) }  # 1o = bugcheck; demais = parametros
        })
    }

    # Hardware (WHEA)
    $r.whea = Try-Get 'whea' { Get-EventosResumo @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $inicio } }

    # Armazenamento (providers + niveis erro/aviso/critico)
    $r.armazenamento = Try-Get 'ev_storage' {
        Get-EventosResumo @{ LogName = 'System'; ProviderName = 'disk', 'Ntfs', 'volmgr', 'stornvme', 'storahci', 'storport', 'iaStorAVC', 'iaStorA', 'partmgr'; Level = 1, 2, 3; StartTime = $inicio }
    }

    # Video/GPU
    $r.video = Try-Get 'ev_video' {
        Get-EventosResumo @{ LogName = 'System'; ProviderName = 'Display', 'nvlddmkm', 'amdkmdag', 'amdwddmg', 'igfx', 'Microsoft-Windows-Dxgkrnl'; Level = 1, 2, 3; StartTime = $inicio }
    }

    # Energia/termica do processador
    $r.energia_cpu = Try-Get 'ev_cpupower' {
        Get-EventosResumo @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Processor-Power'; StartTime = $inicio } 200 2
    }

    # Erros criticos/erro gerais do sistema (excluindo o que ja foi coberto acima)
    $r.sistema_outros = Try-Get 'ev_system' {
        $cobertos = 'Microsoft-Windows-Kernel-Power', 'Microsoft-Windows-WHEA-Logger', 'disk', 'Ntfs', 'volmgr', 'stornvme', 'storahci', 'storport', 'Display', 'nvlddmkm', 'amdkmdag', 'amdwddmg', 'EventLog', 'Microsoft-Windows-WER-SystemErrorReporting', 'DCOM', 'Microsoft-Windows-DistributedCOM'
        @(Get-EventosResumo @{ LogName = 'System'; Level = 1, 2; StartTime = $inicio } 500 2 | Where-Object { $cobertos -notcontains $_.provider } | Select-Object -First 15)
    }

    # Travamentos/falhas de aplicativos (agrupa por executavel)
    $r.apps_falhando = Try-Get 'ev_apps' {
        $x = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error', 'Application Hang'; StartTime = $inicio } -MaxEvents 300 -ErrorAction Stop)
        @($x | ForEach-Object {
            $xml = [xml]$_.ToXml(); $data = @($xml.Event.EventData.Data | ForEach-Object { $_.'#text' })
            [pscustomobject]@{ app = $data[0]; mod = $data[3]; exc = $data[6]; quando = $_.TimeCreated }
        } | Group-Object app | Sort-Object Count -Descending | Select-Object -First 10 | ForEach-Object {
            [ordered]@{ aplicativo = $_.Name; falhas = $_.Count; modulos = @($_.Group.mod | Select-Object -Unique -First 3); excecoes = @($_.Group.exc | Select-Object -Unique -First 3); ultimo = ($_.Group | Sort-Object quando | Select-Object -Last 1).quando.ToString('s') }
        })
    }

    # Dumps (so metadados)
    $r.dumps = Try-Get 'dumps' {
        $md = 'C:\Windows\Minidump'
        $mini = @()
        $negado = $false
        if (Test-Path -LiteralPath $md) {
            try { $mini = @(Get-ChildItem -LiteralPath $md -Filter *.dmp -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 15 | ForEach-Object { [ordered]@{ arquivo = $_.Name; kb = [math]::Round($_.Length / 1KB); data = $_.LastWriteTime.ToString('s') } }) }
            catch [System.UnauthorizedAccessException] { $negado = $true }
        }
        $lk = 'C:\Windows\LiveKernelReports'
        $live = @()
        if (Test-Path -LiteralPath $lk) { $live = @(Get-ChildItem -LiteralPath $lk -Directory -ErrorAction SilentlyContinue | ForEach-Object { [ordered]@{ tipo = $_.Name; arquivos = @(Get-ChildItem -LiteralPath $_.FullName -Filter *.dmp -ErrorAction SilentlyContinue).Count } } | Where-Object { $_.arquivos -gt 0 }) }
        [ordered]@{ minidumps = $mini; minidump_acesso_negado_precisa_admin = $negado; memory_dmp_existe = (Test-Path -LiteralPath 'C:\Windows\MEMORY.DMP'); livekernel = $live }
    }
    $r
}

# =====================================================================
# DRIVERS / DISPOSITIVOS
# =====================================================================
Invoke-Secao 'drivers' {
    $erros = Try-Get 'pnp_erros' {
        @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | ForEach-Object { [ordered]@{ nome = $_.Name; classe = $_.PNPClass; codigo_erro = $_.ConfigManagerErrorCode } })
    }
    $classes = 'DISPLAY', 'NET', 'HDC', 'SCSIADAPTER', 'MEDIA', 'BLUETOOTH', 'USB', 'SYSTEM', 'FIRMWARE'
    $drv = Try-Get 'pnp_drivers' {
        @(Get-CimInstance Win32_PnPSignedDriver | Where-Object { $classes -contains $_.DeviceClass -and $_.DeviceName } |
            Sort-Object DriverDate -Descending | Select-Object -First 40 | ForEach-Object {
            [ordered]@{ classe = $_.DeviceClass; dispositivo = $_.DeviceName; fabricante = $_.Manufacturer; versao = $_.DriverVersion; data = if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { $null } } })
    }
    $hot = Try-Get 'hotfix' { @(Get-HotFix | Where-Object { $_.InstalledOn -and $_.InstalledOn -gt (Get-Date).AddDays(-60) } | Sort-Object InstalledOn -Descending | ForEach-Object { [ordered]@{ kb = $_.HotFixID; data = $_.InstalledOn.ToString('yyyy-MM-dd') } }) }
    [ordered]@{ dispositivos_com_erro = $erros; drivers_chave_mais_recentes = $drv; atualizacoes_ultimos_60d = $hot }
}

# =====================================================================
# REDE
# =====================================================================
Invoke-Secao 'rede' {
    $ad = Try-Get 'netadapter' {
        @(Get-NetAdapter -Physical | ForEach-Object {
            $st = Try-Get 'netstats' { Get-NetAdapterStatistics -Name $_.Name }
            [ordered]@{
                nome = $_.Name; descricao = $_.InterfaceDescription; status = "$($_.Status)"; velocidade = $_.LinkSpeed; tipo = "$($_.PhysicalMediaType)"
                driver_versao = $_.DriverVersion
                descartes_recebidos = if ($st) { $st.ReceivedDiscardedPackets } else { $null }
                erros_recebidos = if ($st) { $st.ReceivedPacketErrors } else { $null }
                descartes_enviados = if ($st) { $st.OutboundDiscardedPackets } else { $null }
                erros_enviados = if ($st) { $st.OutboundPacketErrors } else { $null }
            } })
    }
    $ping = $null
    if ($TesteRede) {
        $ping = Try-Get 'ping_gateway' {
            $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 1).NextHop
            $res = @(Test-Connection -ComputerName $gw -Count 10 -ErrorAction SilentlyContinue)
            [ordered]@{ enviados = 10; respondidos = $res.Count; perda_pct = (10 - $res.Count) * 10
                        latencia_media_ms = if ($res.Count) { [math]::Round((($res | Measure-Object -Property ResponseTime -Average).Average), 1) } else { $null } }
        }
    }
    $ev = Try-Get 'ev_net' { Get-EventosResumo @{ LogName = 'System'; ProviderName = 'Tcpip', 'Microsoft-Windows-DHCP-Client', 'Microsoft-Windows-WLAN-AutoConfig', 'e1dexpress', 'Netwtw10', 'Netwtw14', 'rt640x64', 'Rtwlane'; Level = 1, 2, 3; StartTime = $inicio } 200 2 }
    [ordered]@{ adaptadores = $ad; ping_gateway = $ping; eventos_rede = $ev }
}

# =====================================================================
# TERMICA (leitura WMI e indicativa: frequentemente indisponivel/pouco confiavel)
# =====================================================================
Invoke-Secao 'termica' {
    $zonas = Try-Get 'thermal' {
        @(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | ForEach-Object { [ordered]@{ zona = Short $_.InstanceName 80; temp_c = [math]::Round(($_.CurrentTemperature - 2732) / 10, 1) } })
    }
    $fans = Try-Get 'fan' { @(Get-CimInstance Win32_Fan -ErrorAction Stop | ForEach-Object { [ordered]@{ nome = $_.Name; status = $_.Status } }) }
    [ordered]@{
        zonas_acpi = $zonas; ventoinhas_wmi = $fans
        aviso = 'WMI/ACPI costuma nao refletir a temperatura real da CPU/GPU e muitas placas nao expoem ventoinhas. Para temperatura confiavel use HWiNFO64 (sensores) com o usuario; nao conclua nada so deste campo.'
    }
}

# =====================================================================
# SOFTWARE (so itens relevantes para crash/desempenho; nao lista tudo, por privacidade)
# =====================================================================
Invoke-Secao 'software' {
    $padrao = 'Afterburner|RivaTuner|MSI Center|Dragon Center|Armoury|ROG|iCUE|Corsair|Ryzen Master|Extreme Tuning|XTU|HWiNFO|Throttlestop|OCCT|Prime95|FurMark|Razer|Synapse|NZXT|CAM|Lian Li|SignalRGB|OpenRGB|Norton|McAfee|Avast|AVG|Kaspersky|Bitdefender|ESET|Malwarebytes|Easy Anti-Cheat|BattlEye|Vanguard|VPN|WireGuard|OpenVPN|NordVPN|ExpressVPN|Hamachi|VirtualBox|VMware|Hyper-V|Docker|Wallpaper Engine|Driver Booster|CCleaner|IObit|Samsung Magician|Intel.*Driver|NVIDIA|AMD Software|Radeon'
    $chaves = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $apps = @(foreach ($k in $chaves) { Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.DisplayName -match $padrao } | ForEach-Object { [ordered]@{ nome = $_.DisplayName; versao = $_.DisplayVersion; instalado = $_.InstallDate } } }) | Sort-Object { $_.nome } -Unique
    $inicializacao = Try-Get 'startup_count' {
        $n = 0
        foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run') { $p = Get-ItemProperty $k -ErrorAction SilentlyContinue; if ($p) { $n += @($p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' }).Count } }
        $n
    }
    $def = Try-Get 'defender' { $m = Get-MpComputerStatus -ErrorAction Stop; [ordered]@{ protecao_tempo_real = $m.RealTimeProtectionEnabled; assinaturas_atualizadas = if ($m.AntivirusSignatureLastUpdated) { $m.AntivirusSignatureLastUpdated.ToString('yyyy-MM-dd') } else { $null }; ultima_varredura_rapida = if ($m.QuickScanEndTime) { $m.QuickScanEndTime.ToString('yyyy-MM-dd') } else { $null } } }
    [ordered]@{ apps_de_interesse = $apps; itens_inicializacao_run = $inicializacao; defender = $def }
}

# =====================================================================
# ENERGIA
# =====================================================================
Invoke-Secao 'energia' {
    $plano = Try-Get 'powercfg' { (powercfg /getactivescheme 2>&1 | Out-String).Trim() }
    $bat = Try-Get 'battery' {
        @(Get-CimInstance Win32_Battery -ErrorAction Stop | ForEach-Object { [ordered]@{ carga_pct = $_.EstimatedChargeRemaining; status = $_.BatteryStatus; saude_wmi = "$($_.Status)" } })
    }
    $ac = Try-Get 'acline' { (Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction Stop | Select-Object -First 1 | ForEach-Object { [ordered]@{ ligado_na_tomada = $_.PowerOnline; descarregando = $_.Discharging } }) }
    [ordered]@{ plano_energia = (Short $plano 200); bateria = $bat; fonte_ac = $ac }
}

# ---------- verificacoes N1 opcionais ----------
if ($Profundo) {
    $report.secoes['profundo'] = [ordered]@{ status = 'ok'; dados = [ordered]@{} }
    if (-not $IsAdmin) {
        $report.secoes['profundo'].dados.aviso = 'DISM e sfc exigem administrador: nao executados.'
    } else {
        $report.secoes['profundo'].dados.dism_checkhealth = Try-Get 'dism' { Short ((DISM /Online /Cleanup-Image /CheckHealth 2>&1) | Out-String) 600 }
        $report.secoes['profundo'].dados.sfc_verifyonly   = Try-Get 'sfc' { Short ((sfc /verifyonly 2>&1) -join ' ' -replace "`0", '') 600 }
    }
}

# ---------- normalizacao: campos que sao listas sempre saem como lista ----------
# (PowerShell "desenrola" listas de 1 item e transforma "nenhum resultado" em null.
#  Lista vazia = nenhum item encontrado. Falhas reais ficam em "erros", nao aqui.)
$ListKeys = @('kernel_power_41','desligamento_inesperado_6008','bugchecks_1001','whea','armazenamento','video','energia_cpu',
    'sistema_outros','apps_falhando','resultado_mdsched','dispositivos_com_erro','drivers_chave_mais_recentes','atualizacoes_ultimos_60d',
    'zonas_acpi','ventoinhas_wmi','adaptadores','discos_fisicos','volumes','smart_wmi','smartctl','bateria','minidumps','livekernel',
    'apps_de_interesse','top_processos','processadores','modulos','pagefile','mensagens','codigos','modulos_falha','excecoes','eventos_rede')
function Repair-Lists($o) {
    if ($o -is [System.Collections.IDictionary]) {
        foreach ($k in @($o.Keys)) {
            $v = $o[$k]
            if ($ListKeys -contains $k) {
                if ($null -eq $v) { $o[$k] = @() }
                elseif ($v -isnot [System.Collections.IList] -and $v -isnot [string]) { $o[$k] = @($v) }
            }
            Repair-Lists $o[$k]
        }
    } elseif ($o -is [System.Collections.IList]) { foreach ($i in $o) { Repair-Lists $i } }
}
Repair-Lists $report.secoes

# ---------- saida ----------
$report.meta.duracao_segundos = [math]::Round($sw.Elapsed.TotalSeconds, 1)
if (-not (Test-Path -LiteralPath $Saida)) { New-Item -ItemType Directory -Path $Saida -Force | Out-Null }
$arq = Join-Path $Saida ("coleta-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$json = $report | ConvertTo-Json -Depth 8
# rede de seguranca final: mascara o que sobrou no JSON serializado (barras escapadas)
$json = Protect-Text $json
[System.IO.File]::WriteAllText($arq, $json, (New-Object System.Text.UTF8Encoding($false)))

# ---------- resumo curto (unico texto que precisa entrar no contexto do agente) ----------
Write-Output "ARQUIVO: $arq"
Write-Output ("ADMIN: {0} | IDIOMA: {1} | DURACAO: {2}s | JANELA: {3}d" -f $IsAdmin, (Get-Culture).Name, $report.meta.duracao_segundos, $Dias)
foreach ($k in $report.secoes.Keys) {
    $s = $report.secoes[$k]
    Write-Output ("  [{0}] {1} ({2}s){3}" -f $s.status.ToUpper(), $k, $s.segundos, $(if ($s.status -eq 'erro') { " - $($s.erro)" } else { '' }))
}
if ($report.erros.Count) {
    Write-Output "SUBCOLETAS COM FALHA/INDISPONIVEIS ($($report.erros.Count)):"
    $report.erros | Select-Object -First 15 | ForEach-Object { Write-Output "  - $_" }
}
