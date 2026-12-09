[CmdletBinding()]
param(
    [switch]$InstallToDocuments,
    [switch]$SkipZip
)

$ErrorActionPreference = 'Stop'
$version = '2.0.0'
$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceDir = Join-Path $projectRoot 'src'
$distRoot = Join-Path $projectRoot 'dist'
$releaseDir = Join-Path $distRoot ('Prumo-' + $version)
$stageDir = Join-Path $distRoot ('.staging-Prumo-' + $version + '-' + $PID)
$archiveRoot = Join-Path $distRoot 'archive'

$launcher = Join-Path $sourceDir 'Launcher.cs'
$core = Join-Path $sourceDir 'Prumo.ps1'
$cleanupModule = Join-Path $sourceDir 'Prumo.Cleanup.psm1'
$manifest = Join-Path $sourceDir 'app.manifest'
$required = @($launcher, $core, $cleanupModule, $manifest,
    (Join-Path $projectRoot 'LICENSE'),
    (Join-Path $projectRoot 'README.md'),
    (Join-Path $projectRoot 'GUIA.md'),
    (Join-Path $projectRoot 'CHANGELOG.md'),
    (Join-Path $projectRoot 'docs\SEGURANCA.md'),
    (Join-Path $projectRoot 'docs\screenshots\prumo-v2-main.png'),
    (Join-Path $projectRoot 'docs\screenshots\prumo-v2-cleanup-preview.png'))

foreach ($file in $required) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw ('Required file is missing: ' + $file)
    }
}

if ($PSVersionTable.PSEdition -ne 'Desktop' -or $PSVersionTable.PSVersion.Major -ne 5) {
    throw 'Use Windows PowerShell 5.1 (powershell.exe), not PowerShell 7, to build.'
}

New-Item -ItemType Directory -Path $distRoot -Force | Out-Null
if (Test-Path -LiteralPath $stageDir) {
    $expectedParent = [System.IO.Path]::GetFullPath($distRoot).TrimEnd('\')
    $actualParent = [System.IO.Path]::GetFullPath([System.IO.Path]::GetDirectoryName($stageDir)).TrimEnd('\')
    if (-not [string]::Equals($expectedParent, $actualParent, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Refusing to remove a staging directory outside dist.'
    }
    Remove-Item -LiteralPath $stageDir -Recurse -Force
}
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

$provider = $null
try {
    $exePath = Join-Path $stageDir 'Prumo.exe'
    $provider = New-Object Microsoft.CSharp.CSharpCodeProvider
    $params = New-Object System.CodeDom.Compiler.CompilerParameters
    $params.GenerateExecutable = $true
    $params.GenerateInMemory = $false
    $params.OutputAssembly = $exePath
    $params.IncludeDebugInformation = $false
    $params.CompilerOptions = '/target:winexe /optimize+ /platform:anycpu /win32manifest:"' + $manifest + '"'

    foreach ($assembly in @('System.dll', 'System.Core.dll', 'System.Drawing.dll', 'System.Windows.Forms.dll')) {
        [void]$params.ReferencedAssemblies.Add($assembly)
    }

    $result = $provider.CompileAssemblyFromFile($params, $launcher)
    if ($result.Errors.HasErrors) {
        $messages = @($result.Errors | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
        throw ('Compilation failed:' + [Environment]::NewLine + $messages)
    }

    Copy-Item -LiteralPath $core -Destination (Join-Path $stageDir 'Prumo.ps1') -Force
    Copy-Item -LiteralPath $cleanupModule -Destination (Join-Path $stageDir 'Prumo.Cleanup.psm1') -Force
    Copy-Item -LiteralPath $manifest -Destination (Join-Path $stageDir 'app.manifest') -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSE') -Destination $stageDir -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'README.md') -Destination $stageDir -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'GUIA.md') -Destination $stageDir -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'CHANGELOG.md') -Destination $stageDir -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'SECURITY.md') -Destination $stageDir -Force
    New-Item -ItemType Directory -Path (Join-Path $stageDir 'docs') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\SEGURANCA.md') -Destination (Join-Path $stageDir 'docs\SEGURANCA.md') -Force
    $screenshotDestination = Join-Path $stageDir 'docs\screenshots'
    New-Item -ItemType Directory -Path $screenshotDestination -Force | Out-Null
    foreach ($screenshotName in @('prumo-v2-main.png', 'prumo-v2-cleanup-preview.png')) {
        Copy-Item -LiteralPath (Join-Path $projectRoot ('docs\screenshots\' + $screenshotName)) -Destination $screenshotDestination -Force
    }

    if (-not (Test-Path -LiteralPath $exePath -PathType Leaf) -or (Get-Item -LiteralPath $exePath).Length -lt 8192) {
        throw 'Executable was not created correctly.'
    }

    $metadata = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($exePath)
    if ($metadata.FileVersion -ne '2.0.0.0' -or $metadata.ProductName -ne 'Prumo') {
        throw ('Unexpected executable metadata: FileVersion=' + $metadata.FileVersion + '; ProductName=' + $metadata.ProductName)
    }

    $hashLines = New-Object System.Collections.Generic.List[string]
    Get-ChildItem -LiteralPath $stageDir -File -Recurse | Sort-Object FullName | ForEach-Object {
        $hash = Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256
        $relative = $_.FullName.Substring($stageDir.Length).TrimStart('\')
        $hashLines.Add(($hash.Hash + '  ' + $relative))
    }
    $hashLines | Set-Content -LiteralPath (Join-Path $stageDir 'SHA256SUMS.txt') -Encoding ASCII

    if (Test-Path -LiteralPath $releaseDir) {
        New-Item -ItemType Directory -Path $archiveRoot -Force | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $oldRelease = Join-Path $archiveRoot ('Prumo-' + $version + '-previous-' + $stamp)
        Move-Item -LiteralPath $releaseDir -Destination $oldRelease
        Write-Host ('Previous same-version package preserved at: ' + $oldRelease) -ForegroundColor Yellow
    }

    Move-Item -LiteralPath $stageDir -Destination $releaseDir
}
catch {
    if ($provider) { $provider.Dispose() }
    if (Test-Path -LiteralPath $stageDir) {
        try { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction Stop } catch { }
    }
    throw
}
finally {
    if ($provider) { $provider.Dispose() }
}

if (-not $SkipZip) {
    $zipPath = Join-Path $distRoot ('Prumo-v' + $version + '-windows.zip')
    if (Test-Path -LiteralPath $zipPath) {
        New-Item -ItemType Directory -Path $archiveRoot -Force | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        Move-Item -LiteralPath $zipPath -Destination (Join-Path $archiveRoot ('Prumo-v' + $version + '-previous-' + $stamp + '.zip'))
    }
    Compress-Archive -Path (Join-Path $releaseDir '*') -DestinationPath $zipPath -CompressionLevel Optimal
    Write-Host ('Portable ZIP: ' + $zipPath) -ForegroundColor Cyan
}

if ($InstallToDocuments) {
    $documents = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
    $installDir = Join-Path $documents 'Prumo'
    $existingNames = @('Prumo.exe', 'Prumo.ps1', 'Prumo.Cleanup.psm1', 'app.manifest', 'LICENSE', 'SEGURANCA.md', 'GUIA.md')
    $existingNamesFound = @($existingNames | Where-Object { Test-Path -LiteralPath (Join-Path $installDir $_) -PathType Leaf })
    if ($existingNamesFound.Count -gt 0) {
        $installBackup = Join-Path $projectRoot ('backups\installed-before-v2-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        New-Item -ItemType Directory -Path $installBackup -Force | Out-Null
        foreach ($name in $existingNamesFound) {
            Copy-Item -LiteralPath (Join-Path $installDir $name) -Destination $installBackup -Force
        }
        Write-Host ('Existing installed files preserved at: ' + $installBackup) -ForegroundColor Yellow
    }
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    foreach ($name in @('Prumo.exe', 'Prumo.ps1', 'Prumo.Cleanup.psm1', 'app.manifest', 'LICENSE', 'GUIA.md', 'SECURITY.md')) {
        Copy-Item -LiteralPath (Join-Path $releaseDir $name) -Destination (Join-Path $installDir $name) -Force
    }
    Copy-Item -LiteralPath (Join-Path $releaseDir 'docs\SEGURANCA.md') -Destination (Join-Path $installDir 'SEGURANCA.md') -Force
    New-Item -ItemType Directory -Path (Join-Path $installDir 'Relatorios') -Force | Out-Null
    Write-Host ('Installed portable files to: ' + $installDir) -ForegroundColor Green
}

Write-Host ''
Write-Host ('Prumo ' + $version + ' build succeeded.') -ForegroundColor Green
Write-Host ('Release folder: ' + $releaseDir) -ForegroundColor Cyan
Write-Host 'Keep Prumo.exe, Prumo.ps1 and Prumo.Cleanup.psm1 together.'
