[CmdletBinding()]
param(
    [ValidateSet('Overview', 'CleanupPreview', 'CleanupExecute', 'Audit', 'Battery')]
    [string]$Action = 'Overview',
    [string]$PreviewPath
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }

$Documents = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
$AppRoot = Join-Path $Documents 'Prumo'
$ReportRoot = Join-Path $AppRoot 'Relatorios'
New-Item -ItemType Directory -Path $ReportRoot -Force | Out-Null
$RunId = Get-Date -Format 'yyyyMMdd-HHmmss'
$LogPath = Join-Path $ReportRoot ("Prumo-{0}.log" -f $RunId)

# Keep the application's own reports for 90 days; unrelated files are never touched.
try {
    $reportCutoff = (Get-Date).AddDays(-90)
    $ownedPatterns = @('Prumo-*.log', 'Diagnostico-*.txt', 'Limpeza-*.txt', 'Auditoria-*.txt', 'Arquivos-grandes-*.csv', 'Duplicatas-confirmadas-*.csv', 'Bateria-*.html')
    foreach ($pattern in $ownedPatterns) {
        Get-ChildItem -LiteralPath $ReportRoot -Filter $pattern -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -lt $reportCutoff } |
            Remove-Item -Force -ErrorAction SilentlyContinue
    }
} catch { }

function Write-Log {
    param([Parameter(Mandatory = $true)][string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    Write-Output $line
    try { Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8 } catch { }
}

function New-ReportPath {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [ValidateSet('txt', 'csv', 'html')][string]$Extension = 'txt'
    )
    Join-Path $ReportRoot ("{0}-{1}.{2}" -f $Name, $RunId, $Extension)
}

function Get-ProfileScanRoots {
    $roots = @(
        (Join-Path $env:USERPROFILE 'Downloads'),
        [Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop),
        [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments),
        [Environment]::GetFolderPath([Environment+SpecialFolder]::MyVideos),
        [Environment]::GetFolderPath([Environment+SpecialFolder]::MyPictures)
    )
    $roots | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) } | Select-Object -Unique
}

function Invoke-Overview {
    Write-Log 'DIAGNÓSTICO RÁPIDO'
    $report = New-ReportPath -Name 'Diagnostico' -Extension 'txt'
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('PRUMO - DIAGNÓSTICO')
    $lines.Add(('Data: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')))
    $lines.Add('')

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1
        $uptime = (Get-Date) - $os.LastBootUpTime
        $ramTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
        $ramFree = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
        $ramUsed = [math]::Max([double]0, [double][math]::Round($ramTotal - $ramFree, 2))

        $details = @(
            ('Computador: ' + $computer.Manufacturer + ' ' + $computer.Model),
            ('Windows: ' + $os.Caption + ' | versão ' + $os.Version + ' | build ' + $os.BuildNumber),
            ('Processador: ' + ($cpu.Name.Trim())),
            ('Memória: {0:N2} GB usados de {1:N2} GB ({2:N2} GB livres)' -f $ramUsed, $ramTotal, $ramFree),
            ('Tempo ligado: {0} dias, {1} horas' -f [math]::Floor($uptime.TotalDays), $uptime.Hours)
        )
        foreach ($line in $details) { Write-Log $line; $lines.Add($line) }
    } catch {
        Write-Log ('Não foi possível ler todos os dados do sistema: ' + $_.Exception.Message)
    }

    try {
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop
        $free = [math]::Round($disk.FreeSpace / 1GB, 2)
        $total = [math]::Round($disk.Size / 1GB, 2)
        $driveLetter = $env:SystemDrive.TrimEnd(':')
        $line = ('Disco {0}: {1} GB livres de {2} GB' -f $driveLetter, $free, $total)
        Write-Log $line
        $lines.Add($line)
        if ($free -lt 10) { Write-Log 'Atenção: o espaço livre está abaixo de 10 GB.' }
    } catch { Write-Log 'Não foi possível consultar o espaço do disco.' }

    try {
        $power = (& powercfg.exe /getactivescheme 2>&1 | Out-String).Trim()
        if ($power) { Write-Log ('Plano de energia: ' + $power); $lines.Add('Plano de energia: ' + $power) }
    } catch { }

    try {
        $startupCount = @(Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction Stop).Count
        $line = 'Entradas de inicialização registradas: ' + $startupCount
        Write-Log $line
        $lines.Add($line)
    } catch { }

    try {
        $defender = Get-MpComputerStatus -ErrorAction Stop
        $line = 'Microsoft Defender: antivírus {0}; proteção em tempo real {1}' -f $defender.AntivirusEnabled, $defender.RealTimeProtectionEnabled
        Write-Log $line
        $lines.Add($line)
    } catch { Write-Log 'Estado do Microsoft Defender não disponível por esta interface.' }

    try {
        $physical = @(Get-PhysicalDisk -ErrorAction Stop | Select-Object FriendlyName, MediaType, HealthStatus, OperationalStatus)
        foreach ($item in $physical) {
            $line = 'Unidade física: {0} | {1} | saúde: {2} | estado: {3}' -f $item.FriendlyName, $item.MediaType, $item.HealthStatus, ($item.OperationalStatus -join ', ')
            Write-Log $line
            $lines.Add($line)
        }
    } catch { Write-Log 'Estado SMART/saúde da unidade não disponível por esta interface.' }

    Write-Log 'Processos com maior uso de memória (fotografia do momento):'
    try {
        $top = Get-Process -ErrorAction SilentlyContinue | Sort-Object WorkingSet64 -Descending | Select-Object -First 8
        foreach ($proc in $top) {
            $line = '  {0,-24} {1,8:N0} MB' -f $proc.ProcessName, ($proc.WorkingSet64 / 1MB)
            Write-Log $line
            $lines.Add($line)
        }
    } catch { }

    $lines.Add('')
    $lines.Add('Os dados de processos variam ao longo do uso. O Prumo não encerra processos nem tenta liberar RAM à força.')
    $lines | Set-Content -LiteralPath $report -Encoding UTF8
    Write-Log ('Relatório salvo em: ' + $report)
}

function Get-PrumoPendingCleanupRoot {
    Join-Path $env:LOCALAPPDATA 'Prumo\PendingCleanup'
}

function ConvertTo-PrumoBase64 {
    param([AllowEmptyString()][string]$Value)
    [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Value))
}

function Invoke-CleanupPreview {
    Write-Log 'CLEANUP PREVIEW'
    $modulePath = Join-Path $PSScriptRoot 'Prumo.Cleanup.psm1'
    if (-not (Test-Path -LiteralPath $modulePath -PathType Leaf)) {
        throw 'Cleanup module is missing. Restore the complete Prumo portable folder.'
    }

    Import-Module -Name $modulePath -Force -ErrorAction Stop
    $cleanupRoot = Join-Path $env:LOCALAPPDATA 'Temp'
    $preview = Get-PrumoCleanupPreview -Root $cleanupRoot -AgeDays 7

    $pendingRoot = Get-PrumoPendingCleanupRoot
    $previewPath = ''
    if ([string]::IsNullOrWhiteSpace([string]$preview.EnumerationError) -and $preview.CandidateCount -gt 0) {
        New-Item -ItemType Directory -Path $pendingRoot -Force | Out-Null

        Get-ChildItem -LiteralPath $pendingRoot -Filter 'Cleanup-*.json' -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTimeUtc -lt [DateTime]::UtcNow.AddDays(-1) } |
            Remove-Item -Force -ErrorAction SilentlyContinue

        $previewName = 'Cleanup-' + [guid]::NewGuid().ToString('N') + '.json'
        $previewPath = Join-Path $pendingRoot $previewName
        $json = $preview | ConvertTo-Json -Depth 8 -Compress
        Set-Content -LiteralPath $previewPath -Value $json -Encoding UTF8
    }

    $names = @($preview.Candidates | Select-Object -First 8 | ForEach-Object { [string]$_.Name }) -join ([Environment]::NewLine)
    $countText = ([int]$preview.CandidateCount).ToString([Globalization.CultureInfo]::InvariantCulture)
    $bytesText = ([int64]$preview.CandidateBytes).ToString([Globalization.CultureInfo]::InvariantCulture)
    $skippedText = (@($preview.Skipped).Count).ToString([Globalization.CultureInfo]::InvariantCulture)

    $marker = @(
        'PRUMO_CLEANUP_PREVIEW',
        $countText,
        $bytesText,
        $skippedText,
        (ConvertTo-PrumoBase64 -Value $previewPath),
        (ConvertTo-PrumoBase64 -Value $names),
        (ConvertTo-PrumoBase64 -Value ([string]$preview.EnumerationError))
    ) -join '|'
    Write-Output $marker

    if (-not [string]::IsNullOrWhiteSpace([string]$preview.EnumerationError)) {
        Write-Log ('Could not enumerate the Temp folder: ' + $preview.EnumerationError)
        return
    }

    Write-Log ('Allowed root: ' + $cleanupRoot)
    Write-Log 'Criteria: ordinary files directly in the Temp root, older than 7 days.'
    Write-Log 'Subfolders, Windows Temp, recent files, hidden/system/read-only/offline/cloud/reparse files are excluded.'
    Write-Log ('Candidates: {0}; estimated size: {1:N2} MB.' -f $preview.CandidateCount, ($preview.CandidateBytes / 1MB))
    Write-Log ('Special-attribute items skipped: ' + @($preview.Skipped).Count)
    if ($preview.CandidateCount -eq 0) { Write-Log 'No eligible files. Nothing was removed.' }
}

function Resolve-PrumoPendingPreviewPath {
    param([Parameter(Mandatory = $true)][string]$Path)

    $pendingRoot = [System.IO.Path]::GetFullPath((Get-PrumoPendingCleanupRoot)).TrimEnd('\')
    $normalized = [System.IO.Path]::GetFullPath($Path)
    $parent = [System.IO.Path]::GetFullPath([System.IO.Path]::GetDirectoryName($normalized)).TrimEnd('\')
    $leaf = [System.IO.Path]::GetFileName($normalized)

    if (-not [string]::Equals($parent, $pendingRoot, [StringComparison]::OrdinalIgnoreCase) -or
        $leaf -notmatch '^Cleanup-[0-9a-f]{32}\.json$') {
        throw 'Invalid preview file name or location.'
    }
    if (-not [System.IO.File]::Exists($normalized)) { throw 'Preview does not exist or was already used.' }

    $item = Get-Item -LiteralPath $normalized -Force -ErrorAction Stop
    if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Preview is a reparse point. Execution was blocked.'
    }
    if ($item.Length -gt 5MB) { throw 'Preview file exceeds the allowed size.' }

    return $normalized
}

function Invoke-SafeCleanup {
    param([Parameter(Mandatory = $true)][string]$Path)

    $validatedPath = Resolve-PrumoPendingPreviewPath -Path $Path
    Write-Log 'CLEANUP EXECUTION'
    try {
        $previewJson = Get-Content -LiteralPath $validatedPath -Raw -Encoding UTF8
        $preview = $previewJson | ConvertFrom-Json -ErrorAction Stop
        if (-not [string]::IsNullOrWhiteSpace([string]$preview.EnumerationError)) {
            throw 'The preview contains an enumeration error. No files were removed.'
        }

        $modulePath = Join-Path $PSScriptRoot 'Prumo.Cleanup.psm1'
        Import-Module -Name $modulePath -Force -ErrorAction Stop
        $result = Invoke-PrumoCleanup -Preview $preview

        Write-Log ('Files removed: ' + $result.RemovedCount)
        Write-Log ('Space freed: {0:N2} MB' -f ($result.RemovedBytes / 1MB))
        Write-Log ('Skipped due to changes, locks or permissions: ' + $result.SkippedCount)
        foreach ($item in $result.Skipped) {
            Write-Log ('SKIPPED: {0} | {1}' -f $item.Name, $item.Reason)
        }

        $report = New-ReportPath -Name 'Limpeza' -Extension 'txt'
        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add('PRUMO - SAFE CLEANUP REPORT')
        $lines.Add(('Date: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
        $lines.Add(('Root: ' + $result.Root))
        $lines.Add('Rule: files directly in the current user Temp folder, older than 7 days.')
        $lines.Add('Subfolders, Windows Temp, personal files, hidden/system/read-only/offline/cloud/reparse files are excluded.')
        $lines.Add(('Files removed: ' + $result.RemovedCount))
        $lines.Add(('Space freed: {0:N2} MB' -f ($result.RemovedBytes / 1MB)))
        $lines.Add(('Items skipped: ' + $result.SkippedCount))
        $lines.Add('')
        $lines.Add('REMOVED')
        foreach ($item in $result.Removed) { $lines.Add(('{0} | {1} bytes' -f $item.Name, $item.Bytes)) }
        $lines.Add('')
        $lines.Add('SKIPPED')
        foreach ($item in $result.Skipped) { $lines.Add(('{0} | {1}' -f $item.Name, $item.Reason)) }
        $lines | Set-Content -LiteralPath $report -Encoding UTF8
        Write-Log ('Local report saved: ' + $report)
    }
    finally {
        # Preview is single-use.
        try { Remove-Item -LiteralPath $validatedPath -Force -ErrorAction SilentlyContinue } catch { }
    }
}
function Invoke-FileAudit {
    Write-Log 'AUDITORIA DE ARQUIVOS'
    Write-Log 'Pastas: Downloads, Área de Trabalho, Documentos, Vídeos e Imagens.'
    Write-Log 'Limite: 20.000 arquivos ou 45 segundos. Nada será apagado.'

    $skipNames = @('node_modules', '.git', '.svn', 'AppData', '.cache', 'Packages', 'WindowsApps', 'Prumo')
    $stack = New-Object 'System.Collections.Generic.Stack[string]'
    foreach ($root in (Get-ProfileScanRoots)) { $stack.Push($root) }
    $large = New-Object System.Collections.Generic.List[object]
    $scanned = 0
    $scanLimit = 20000
    $deadline = (Get-Date).AddSeconds(45)
    $truncated = $false

    while ($stack.Count -gt 0 -and $scanned -lt $scanLimit -and (Get-Date) -lt $deadline) {
        $current = $stack.Pop()
        try { $children = Get-ChildItem -LiteralPath $current -Force -ErrorAction Stop }
        catch { continue }
        foreach ($item in $children) {
            if ($item.PSIsContainer) {
                if (($skipNames -notcontains $item.Name) -and (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0)) {
                    $stack.Push($item.FullName)
                }
            } else {
                $scanned++
                if ($item.Length -ge 50MB) {
                    $large.Add([pscustomobject]@{
                        Nome = $item.Name
                        TamanhoMB = [math]::Round($item.Length / 1MB, 2)
                        Bytes = [long]$item.Length
                        Extensao = $item.Extension
                        ModificadoEm = $item.LastWriteTime
                        Caminho = $item.FullName
                    })
                }
                if ($scanned -ge $scanLimit -or (Get-Date) -ge $deadline) { $truncated = $true; break }
            }
        }
    }
    if ($stack.Count -gt 0) { $truncated = $true }

    $ordered = @($large | Sort-Object Bytes -Descending)
    $largeCsv = New-ReportPath -Name 'Arquivos-grandes' -Extension 'csv'
    if ($ordered.Count -gt 0) {
        $ordered | Select-Object Nome, TamanhoMB, Extensao, ModificadoEm, Caminho | Export-Csv -LiteralPath $largeCsv -NoTypeInformation -Encoding UTF8
    }

    Write-Log ('Arquivos analisados: {0}; arquivos com 50 MB ou mais: {1}' -f $scanned, $ordered.Count)
    if ($truncated) { Write-Log 'Atenção: a varredura atingiu o limite e o resultado é parcial.' }
    foreach ($file in ($ordered | Select-Object -First 20)) {
        Write-Log ('{0,8} MB | {1}' -f $file.TamanhoMB, $file.Caminho)
    }

    $duplicates = New-Object System.Collections.Generic.List[object]
    $hashBudget = 50
    $hashed = 0
    $sameSizeGroups = @($ordered | Group-Object Bytes | Where-Object { $_.Count -gt 1 } | Sort-Object { [long]$_.Name })
    foreach ($group in $sameSizeGroups) {
        if (($hashed + $group.Count) -gt $hashBudget) { continue }
        $hashList = New-Object System.Collections.Generic.List[object]
        foreach ($file in $group.Group) {
            try {
                $hash = Get-FileHash -LiteralPath $file.Caminho -Algorithm SHA256 -ErrorAction Stop
                $hashList.Add([pscustomobject]@{ Caminho = $file.Caminho; SHA256 = $hash.Hash; TamanhoMB = $file.TamanhoMB })
                $hashed++
            } catch { }
        }
        foreach ($same in ($hashList | Group-Object SHA256 | Where-Object { $_.Count -gt 1 })) {
            foreach ($entry in $same.Group) { $duplicates.Add($entry) }
        }
    }

    if ($duplicates.Count -gt 0) {
        $duplicateCsv = New-ReportPath -Name 'Duplicatas-confirmadas' -Extension 'csv'
        $duplicates | Export-Csv -LiteralPath $duplicateCsv -NoTypeInformation -Encoding UTF8
        Write-Log ('Duplicatas exatas confirmadas por SHA-256: {0} arquivo(s).' -f $duplicates.Count)
        Write-Log ('CSV de duplicatas: ' + $duplicateCsv)
    } else {
        Write-Log 'Nenhuma duplicata exata foi confirmada dentro do limite de hash.'
    }

    $report = New-ReportPath -Name 'Auditoria' -Extension 'txt'
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('PRUMO - AUDITORIA DE ARQUIVOS')
    $lines.Add(('Data: ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')))
    $lines.Add(('Arquivos analisados: ' + $scanned))
    $lines.Add(('Resultado parcial: ' + $truncated))
    $lines.Add(('Arquivos com 50 MB ou mais: ' + $ordered.Count))
    $lines.Add('')
    $lines.Add('MAIORES ARQUIVOS')
    foreach ($file in ($ordered | Select-Object -First 30)) { $lines.Add(('{0} MB | {1}' -f $file.TamanhoMB, $file.Caminho)) }
    $lines.Add('')
    $lines.Add('DUPLICATAS EXATAS')
    if ($duplicates.Count -eq 0) { $lines.Add('Nenhuma duplicata exata confirmada dentro do limite de análise.') }
    else { foreach ($entry in $duplicates) { $lines.Add(('SHA-256: {0} | {1}' -f $entry.SHA256, $entry.Caminho)) } }
    $lines.Add('')
    $lines.Add('A auditoria não apaga nada. Duplicatas são consideradas exatas somente quando o SHA-256 coincide.')
    $lines.Add('Pastas ignoradas: node_modules, .git, .svn, AppData, .cache, Packages, WindowsApps e Prumo.')
    $lines | Set-Content -LiteralPath $report -Encoding UTF8
    if ($ordered.Count -gt 0) { Write-Log ('CSV de arquivos grandes: ' + $largeCsv) }
    Write-Log ('Relatório salvo em: ' + $report)
}

function Invoke-BatteryReport {
    Write-Log 'RELATÓRIO DE BATERIA'
    $path = New-ReportPath -Name 'Bateria' -Extension 'html'
    try {
        $null = & powercfg.exe /batteryreport /output $path 2>&1
        if (Test-Path -LiteralPath $path) {
            Write-Log ('Relatório de bateria criado: ' + $path)
            Write-Log 'A saúde estimada depende das informações que o firmware da bateria fornece ao Windows.'
        } else {
            Write-Log 'O Windows não criou um relatório. Este computador pode não expor dados de bateria.'
        }
    } catch { Write-Log ('Não foi possível gerar o relatório: ' + $_.Exception.Message) }
}

try {
    switch ($Action) {
        'Overview' { Invoke-Overview }
        'CleanupPreview' { Invoke-CleanupPreview }
        'CleanupExecute' { Invoke-SafeCleanup -Path $PreviewPath }
        'Audit'    { Invoke-FileAudit }
        'Battery'  { Invoke-BatteryReport }
    }
} catch {
    Write-Log ('ERRO: ' + $_.Exception.Message)
    exit 1
}

exit 0
