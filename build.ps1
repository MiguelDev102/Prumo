[CmdletBinding()]
param([switch]$InstallToDocuments)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceDir = Join-Path $projectRoot 'src'
$distRoot = Join-Path $projectRoot 'dist'
$distDir = Join-Path $distRoot 'Prumo'
$launcher = Join-Path $sourceDir 'Launcher.cs'
$core = Join-Path $sourceDir 'Prumo.ps1'
$manifest = Join-Path $sourceDir 'app.manifest'

foreach ($required in @($launcher, $core, $manifest)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Arquivo-fonte ausente: $required" }
}

if ($PSVersionTable.PSEdition -ne 'Desktop' -or $PSVersionTable.PSVersion.Major -ne 5) {
    throw 'Abra o Windows PowerShell 5.1 (powershell.exe), não o PowerShell 7 (pwsh.exe), para compilar.'
}

if (Test-Path -LiteralPath $distDir) { Remove-Item -LiteralPath $distDir -Recurse -Force }
New-Item -ItemType Directory -Path $distDir -Force | Out-Null

$exePath = Join-Path $distDir 'Prumo.exe'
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
$provider.Dispose()

if ($result.Errors.HasErrors) {
    $messages = @($result.Errors | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
    throw "Falha ao compilar Prumo.exe:`n$messages"
}

Copy-Item -LiteralPath $core -Destination (Join-Path $distDir 'Prumo.ps1') -Force
Copy-Item -LiteralPath $manifest -Destination (Join-Path $distDir 'app.manifest') -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSE') -Destination $distDir -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\SEGURANCA.md') -Destination (Join-Path $distDir 'SEGURANCA.md') -Force

if (-not (Test-Path -LiteralPath $exePath) -or (Get-Item -LiteralPath $exePath).Length -lt 8192) {
    throw 'O executável não foi criado corretamente.'
}

Write-Host ''
Write-Host 'Prumo compilado com sucesso.' -ForegroundColor Green
Write-Host ('Pasta portátil: ' + $distDir) -ForegroundColor Cyan
Write-Host 'Mantenha Prumo.exe e Prumo.ps1 na mesma pasta.'

if ($InstallToDocuments) {
    $documents = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
    $installDir = Join-Path $documents 'Prumo'
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $distDir 'Prumo.exe') -Destination $installDir -Force
    Copy-Item -LiteralPath (Join-Path $distDir 'Prumo.ps1') -Destination $installDir -Force
    Copy-Item -LiteralPath (Join-Path $distDir 'app.manifest') -Destination $installDir -Force
    Copy-Item -LiteralPath (Join-Path $distDir 'LICENSE') -Destination $installDir -Force
    Copy-Item -LiteralPath (Join-Path $distDir 'SEGURANCA.md') -Destination $installDir -Force
    New-Item -ItemType Directory -Path (Join-Path $installDir 'Relatorios') -Force | Out-Null
    Write-Host ('Instalado em: ' + $installDir) -ForegroundColor Green
    Start-Process -FilePath (Join-Path $installDir 'Prumo.exe') -WorkingDirectory $installDir
}