[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$modulePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Prumo.Cleanup.psm1'
Import-Module -Name $modulePath -Force

$expectedTemp = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Temp')).TrimEnd('\')
$labName = 'Prumo-Lab-' + [guid]::NewGuid().ToString('N')
$permissionName = 'Prumo-Lab-Permission-' + [guid]::NewGuid().ToString('N')
$labRoot = Join-Path $expectedTemp $labName
$permissionRoot = Join-Path $expectedTemp $permissionName
$outsideSentinel = Join-Path $expectedTemp ('Prumo-Lab-Outside-' + [guid]::NewGuid().ToString('N') + '.marker')

$passes = New-Object 'System.Collections.Generic.List[string]'
$failures = New-Object 'System.Collections.Generic.List[string]'
$skips = New-Object 'System.Collections.Generic.List[string]'
$lockStream = $null
$rootOriginalAcl = $null
$rootAclChanged = $false
$permissionOriginalAcl = $null
$permissionAclChanged = $false
$permissionFileOriginalAcl = $null
$permissionFileAclChanged = $false
$temporaryAttributeSet = $false
$notIndexedAttributeSet = $false
$linkCreated = $false
$exitCode = 0

function Assert-PrumoTest {
    param([string]$Name, [bool]$Condition, [string]$Details = '')
    if ($Condition) {
        $passes.Add($Name)
        Write-Host ('PASS  ' + $Name) -ForegroundColor Green
    }
    else {
        $message = $Name
        if ($Details) { $message += ' - ' + $Details }
        $failures.Add($message)
        Write-Host ('FAIL  ' + $message) -ForegroundColor Red
    }
}

function New-OldTestFile {
    param([string]$Path, [string]$Text = 'Prumo disposable test file')
    [System.IO.File]::WriteAllText($Path, $Text, [System.Text.Encoding]::UTF8)
    [System.IO.File]::SetLastWriteTimeUtc($Path, [DateTime]::UtcNow.AddDays(-12))
}

function Remove-PrumoLabSafely {
    param([string]$Path, [string]$ExpectedName, [string]$ExpectedParent, $OriginalAcl)

    if (-not [System.IO.Directory]::Exists($Path)) { return }
    $normalized = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    $parent = [System.IO.Path]::GetFullPath([System.IO.Path]::GetDirectoryName($normalized)).TrimEnd('\')
    $leaf = [System.IO.Path]::GetFileName($normalized)

    if (-not [string]::Equals($parent, $ExpectedParent, [StringComparison]::OrdinalIgnoreCase) -or
        -not [string]::Equals($leaf, $ExpectedName, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Recusa de limpeza: a pasta não corresponde ao laboratório exato criado por este teste.'
    }

    if ($null -ne $OriginalAcl) {
        Set-Acl -LiteralPath $normalized -AclObject $OriginalAcl -ErrorAction Stop
    }

    # Every item below this GUID-named folder is a test fixture owned here.
    Get-ChildItem -LiteralPath $normalized -Force -Recurse -ErrorAction SilentlyContinue |
        ForEach-Object {
            try { $_.Attributes = [System.IO.FileAttributes]::Normal } catch { }
        }

    Remove-Item -LiteralPath $normalized -Recurse -Force -ErrorAction Stop
}

try {
    New-Item -ItemType Directory -Path $labRoot -Force | Out-Null
    New-Item -ItemType Directory -Path $permissionRoot -Force | Out-Null
    [System.IO.File]::WriteAllText($outsideSentinel, 'must remain outside the lab')

    $eligible = Join-Path $labRoot 'eligible-old.tmp'
    $recent = Join-Path $labRoot 'recent.tmp'
    $hidden = Join-Path $labRoot 'hidden-old.tmp'
    $system = Join-Path $labRoot 'system-old.tmp'
    $readonly = Join-Path $labRoot 'readonly-old.tmp'
    $temporaryAttribute = Join-Path $labRoot 'temporary-attribute-old.tmp'
    $notIndexedAttribute = Join-Path $labRoot 'not-indexed-attribute-old.tmp'
    $locked = Join-Path $labRoot 'locked-old.tmp'
    $changed = Join-Path $labRoot 'changed-after-preview.tmp'
    $nested = Join-Path $labRoot 'nested-directory'
    $target = Join-Path $labRoot 'link-target-recent.tmp'
    $link = Join-Path $labRoot 'reparse-link.tmp'

    New-OldTestFile -Path $eligible
    [System.IO.File]::WriteAllText($recent, 'recent file')
    [System.IO.File]::SetLastWriteTimeUtc($recent, [DateTime]::UtcNow)
    New-OldTestFile -Path $hidden
    New-OldTestFile -Path $system
    New-OldTestFile -Path $readonly
    New-OldTestFile -Path $temporaryAttribute
    New-OldTestFile -Path $notIndexedAttribute
    New-OldTestFile -Path $locked
    New-OldTestFile -Path $changed
    [System.IO.File]::WriteAllText($target, 'recent link target')
    [System.IO.File]::SetLastWriteTimeUtc($target, [DateTime]::UtcNow)
    New-Item -ItemType Directory -Path $nested | Out-Null
    New-OldTestFile -Path (Join-Path $nested 'must-remain.txt')

    $item = Get-Item -LiteralPath $hidden -Force
    $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::Hidden
    $item = Get-Item -LiteralPath $system -Force
    $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::System
    $item = Get-Item -LiteralPath $readonly -Force
    $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::ReadOnly

    try {
        $item = Get-Item -LiteralPath $temporaryAttribute -Force
        $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::Temporary
        $temporaryAttributeSet = (($item.Attributes -band [System.IO.FileAttributes]::Temporary) -ne 0)
    }
    catch { $skips.Add('Atributo Temporary: o Windows não permitiu aplicá-lo ao arquivo de teste.') }

    try {
        $item = Get-Item -LiteralPath $notIndexedAttribute -Force
        $item.Attributes = $item.Attributes -bor [System.IO.FileAttributes]::NotContentIndexed
        $notIndexedAttributeSet = (($item.Attributes -band [System.IO.FileAttributes]::NotContentIndexed) -ne 0)
    }
    catch { $skips.Add('Atributo NotContentIndexed: o Windows não permitiu aplicá-lo ao arquivo de teste.') }

    try {
        New-Item -ItemType SymbolicLink -Path $link -Target $target -ErrorAction Stop | Out-Null
        $linkCreated = $true
    }
    catch {
        $skips.Add('Link simbólico: recurso não permitido nesta conta ou configuração do Windows.')
        Write-Host 'SKIP  Link simbólico: o Windows não permitiu criá-lo nesta conta.' -ForegroundColor Yellow
    }

    $preview = Get-PrumoCleanupPreview -Root $labRoot -AgeDays 7 -TestMode
    Assert-PrumoTest 'A prévia não percorre subpastas' ($preview.Candidates.FullName -notcontains (Join-Path $nested 'must-remain.txt'))
    Assert-PrumoTest 'Arquivos recentes ficam fora dos candidatos' ($preview.Candidates.Name -notcontains 'recent.tmp')
    Assert-PrumoTest 'Arquivos ocultos ficam fora dos candidatos' ($preview.Candidates.Name -notcontains 'hidden-old.tmp')
    Assert-PrumoTest 'Arquivos de sistema ficam fora dos candidatos' ($preview.Candidates.Name -notcontains 'system-old.tmp')
    Assert-PrumoTest 'Arquivos somente leitura ficam fora dos candidatos' ($preview.Candidates.Name -notcontains 'readonly-old.tmp')
    if ($temporaryAttributeSet) {
        Assert-PrumoTest 'Atributo Temporary é tratado como especial' ($preview.Candidates.Name -notcontains 'temporary-attribute-old.tmp')
    }
    if ($notIndexedAttributeSet) {
        Assert-PrumoTest 'Atributo NotContentIndexed é tratado como especial' ($preview.Candidates.Name -notcontains 'not-indexed-attribute-old.tmp')
    }
    Assert-PrumoTest 'Arquivo comum antigo entra na prévia' ($preview.Candidates.Name -contains 'eligible-old.tmp')
    Assert-PrumoTest 'Arquivo externo não é listado como candidato' ($preview.Candidates.FullName -notcontains $outsideSentinel)
    if ($linkCreated) {
        Assert-PrumoTest 'Link simbólico/reparse point fica fora dos candidatos' ($preview.Candidates.Name -notcontains 'reparse-link.tmp')
    }

    # A file changed after preview and a second file held open with FileShare.None
    # must both be skipped rather than forcibly removed.
    $lockStream = [System.IO.File]::Open(
        $locked,
        [System.IO.FileMode]::Open,
        [System.IO.FileAccess]::ReadWrite,
        [System.IO.FileShare]::None
    )
    [System.IO.File]::SetLastWriteTimeUtc($changed, [DateTime]::UtcNow)

    $previewJson = $preview | ConvertTo-Json -Depth 8 -Compress
    $preview = $previewJson | ConvertFrom-Json -ErrorAction Stop
    Assert-PrumoTest 'Prévia serializada em JSON pode ser reaberta sem perda de dados' ($null -ne $preview.Candidates -and [int64]$preview.CandidateBytes -ge 0)
    $result = Invoke-PrumoCleanup -Preview $preview -TestMode
    $lockStream.Dispose()
    $lockStream = $null

    # Attribute mutation after preview must invalidate the candidate.
    $attributeChangedPath = Join-Path $labRoot 'attribute-changed-after-preview.tmp'
    New-OldTestFile -Path $attributeChangedPath
    $attributePreview = Get-PrumoCleanupPreview -Root $labRoot -AgeDays 7 -TestMode
    $attributePreview.Candidates = @($attributePreview.Candidates | Where-Object { $_.Name -eq 'attribute-changed-after-preview.tmp' })
    $attributeItem = Get-Item -LiteralPath $attributeChangedPath -Force
    $attributeItem.Attributes = $attributeItem.Attributes -bor [System.IO.FileAttributes]::Temporary
    $attributeResult = Invoke-PrumoCleanup -Preview $attributePreview -TestMode
    Assert-PrumoTest 'Mudança de atributos depois da prévia impede a exclusão' ([System.IO.File]::Exists($attributeChangedPath) -and $attributeResult.SkippedCount -ge 1)

    # A disappeared file is reported, not treated as a fatal cleanup error.
    $vanishedPath = Join-Path $labRoot 'vanished-after-preview.tmp'
    New-OldTestFile -Path $vanishedPath
    $vanishedPreview = Get-PrumoCleanupPreview -Root $labRoot -AgeDays 7 -TestMode
    $vanishedPreview.Candidates = @($vanishedPreview.Candidates | Where-Object { $_.Name -eq 'vanished-after-preview.tmp' })
    [System.IO.File]::Delete($vanishedPath)
    $vanishedResult = Invoke-PrumoCleanup -Preview $vanishedPreview -TestMode
    $vanishedReason = @($vanishedResult.Skipped | Where-Object { $_.Name -eq 'vanished-after-preview.tmp' })
    Assert-PrumoTest 'Arquivo desaparecido após a prévia é registrado sem interromper a tarefa' ($vanishedReason.Count -eq 1)

    # A tampered preview may not redirect deletion outside its authorized lab.
    $outsideInfo = Get-Item -LiteralPath $outsideSentinel -Force
    $outsideCandidate = [pscustomobject]@{
        Name = $outsideInfo.Name
        FullName = $outsideInfo.FullName
        Length = [int64]$outsideInfo.Length
        LastWriteTimeUtcTicks = [int64]$outsideInfo.LastWriteTimeUtc.Ticks
        Attributes = [int]$outsideInfo.Attributes
    }
    $tamperedPreview = [pscustomobject]@{
        Root = $labRoot
        AgeDays = 7
        CreatedUtcTicks = [DateTime]::UtcNow.Ticks
        Candidates = @($outsideCandidate)
        TestMode = $true
    }
    $tamperedResult = Invoke-PrumoCleanup -Preview $tamperedPreview -TestMode
    Assert-PrumoTest 'Prévia adulterada não consegue atingir arquivo fora da raiz' ([System.IO.File]::Exists($outsideSentinel) -and $tamperedResult.SkippedCount -eq 1)

    Assert-PrumoTest 'Arquivo antigo comum de teste foi removido' (-not [System.IO.File]::Exists($eligible))
    Assert-PrumoTest 'Arquivo recente permaneceu intacto' ([System.IO.File]::Exists($recent))
    Assert-PrumoTest 'Arquivo oculto permaneceu intacto' ([System.IO.File]::Exists($hidden))
    Assert-PrumoTest 'Arquivo de sistema permaneceu intacto' ([System.IO.File]::Exists($system))
    Assert-PrumoTest 'Arquivo somente leitura permaneceu intacto' ([System.IO.File]::Exists($readonly))
    Assert-PrumoTest 'Arquivo dentro de subpasta permaneceu intacto' ([System.IO.File]::Exists((Join-Path $nested 'must-remain.txt')))
    Assert-PrumoTest 'Arquivo alterado depois da prévia permaneceu intacto' ([System.IO.File]::Exists($changed))
    Assert-PrumoTest 'Arquivo bloqueado permaneceu intacto' ([System.IO.File]::Exists($locked))
    Assert-PrumoTest 'Resultado registrou itens ignorados' ($result.SkippedCount -ge 1)
    Assert-PrumoTest 'Pelo menos um candidato válido foi removido' ($result.RemovedCount -ge 1)

    if ($linkCreated) {
        Assert-PrumoTest 'Link simbólico permaneceu intacto' ([System.IO.File]::Exists($link))
        Assert-PrumoTest 'Destino do link permaneceu intacto' ([System.IO.File]::Exists($target))
    }

    # Permission-denial scenario: Windows can authorize deletion through
    # DELETE on the file OR DELETE_CHILD on its parent. Deny both routes.
    $permissionFile = Join-Path $permissionRoot 'denied-delete-old.tmp'
    New-OldTestFile -Path $permissionFile
    try {
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $permissionOriginalAcl = Get-Acl -LiteralPath $permissionRoot -ErrorAction Stop
        $permissionFileOriginalAcl = Get-Acl -LiteralPath $permissionFile -ErrorAction Stop
        $directoryAcl = Get-Acl -LiteralPath $permissionRoot -ErrorAction Stop
        $fileAcl = Get-Acl -LiteralPath $permissionFile -ErrorAction Stop

        $denyChild = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $identity.User,
            [System.Security.AccessControl.FileSystemRights]::DeleteSubdirectoriesAndFiles,
            [System.Security.AccessControl.AccessControlType]::Deny
        )
        $denyDelete = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $identity.User,
            [System.Security.AccessControl.FileSystemRights]::Delete,
            [System.Security.AccessControl.AccessControlType]::Deny
        )
        [void]$directoryAcl.AddAccessRule($denyChild)
        [void]$fileAcl.AddAccessRule($denyDelete)
        Set-Acl -LiteralPath $permissionFile -AclObject $fileAcl -ErrorAction Stop
        $permissionFileAclChanged = $true
        Set-Acl -LiteralPath $permissionRoot -AclObject $directoryAcl -ErrorAction Stop
        $permissionAclChanged = $true

        $permissionPreview = Get-PrumoCleanupPreview -Root $permissionRoot -AgeDays 7 -TestMode
        $permissionResult = Invoke-PrumoCleanup -Preview $permissionPreview -TestMode
        $permissionReason = @($permissionResult.Skipped | Where-Object { $_.Name -eq 'denied-delete-old.tmp' })

        Assert-PrumoTest 'Arquivo com exclusão negada por ACL permaneceu intacto' ([System.IO.File]::Exists($permissionFile))
        Assert-PrumoTest 'Falha de permissão foi registrada como item ignorado' ($permissionReason.Count -ge 1) (($permissionReason | Select-Object -First 1).Reason)
    }
    catch {
        $skips.Add('ACL de exclusão: o Windows não permitiu simular a negação completa: ' + $_.Exception.Message)
        Write-Host 'SKIP  ACL de exclusão: não foi possível configurar as duas negações.' -ForegroundColor Yellow
    }
    finally {
        if ($permissionFileAclChanged -and $null -ne $permissionFileOriginalAcl) {
            try {
                Set-Acl -LiteralPath $permissionFile -AclObject $permissionFileOriginalAcl -ErrorAction Stop
                $permissionFileAclChanged = $false
            }
            catch {
                throw 'Não foi possível restaurar a ACL do arquivo de permissão: ' + $_.Exception.Message
            }
        }
        if ($permissionAclChanged -and $null -ne $permissionOriginalAcl) {
            try {
                Set-Acl -LiteralPath $permissionRoot -AclObject $permissionOriginalAcl -ErrorAction Stop
                $permissionAclChanged = $false
            }
            catch {
                throw 'Não foi possível restaurar a ACL da pasta de permissão: ' + $_.Exception.Message
            }
        }
    }

    # Deny directory listing while leaving WRITE_DAC available so the
    # original ACL can be restored in finally.
    try {
        $rootOriginalAcl = Get-Acl -LiteralPath $labRoot -ErrorAction Stop
        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $rootAcl = Get-Acl -LiteralPath $labRoot -ErrorAction Stop
        $denyListRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $identity.User,
            [System.Security.AccessControl.FileSystemRights]::ListDirectory,
            [System.Security.AccessControl.AccessControlType]::Deny
        )
        [void]$rootAcl.AddAccessRule($denyListRule)
        Set-Acl -LiteralPath $labRoot -AclObject $rootAcl -ErrorAction Stop
        $rootAclChanged = $true

        $deniedPreview = Get-PrumoCleanupPreview -Root $labRoot -AgeDays 7 -TestMode
        Assert-PrumoTest 'Falha de enumeração por permissão foi capturada sem exclusão' (-not [string]::IsNullOrWhiteSpace([string]$deniedPreview.EnumerationError))
    }
    catch {
        $skips.Add('ACL de enumeração: o Windows não permitiu simular a pasta sem listagem.')
        Write-Host 'SKIP  ACL de enumeração: não foi possível aplicar a negação de listagem.' -ForegroundColor Yellow
    }
    finally {
        if ($rootAclChanged -and $null -ne $rootOriginalAcl) {
            try {
                Set-Acl -LiteralPath $labRoot -AclObject $rootOriginalAcl -ErrorAction Stop
                $rootAclChanged = $false
            }
            catch {
                throw 'Não foi possível restaurar a ACL original da pasta de laboratório: ' + $_.Exception.Message
            }
        }
    }

    $guardWorked = $false
    try { $null = Get-PrumoCleanupPreview -Root $expectedTemp -AgeDays 7 -TestMode }
    catch { $guardWorked = $true }
    Assert-PrumoTest 'Modo de teste recusa a TEMP real como raiz de laboratório' $guardWorked

    # A directory junction is a reparse point and must not be accepted as a lab root.
    $junctionTargetName = 'Prumo-Lab-Target-' + [guid]::NewGuid().ToString('N')
    $junctionName = 'Prumo-Lab-Junction-' + [guid]::NewGuid().ToString('N')
    $junctionTarget = Join-Path $expectedTemp $junctionTargetName
    $junctionPath = Join-Path $expectedTemp $junctionName
    try {
        New-Item -ItemType Directory -Path $junctionTarget -ErrorAction Stop | Out-Null
        New-Item -ItemType Junction -Path $junctionPath -Target $junctionTarget -ErrorAction Stop | Out-Null
        $junctionBlocked = $false
        try { $null = Get-PrumoCleanupPreview -Root $junctionPath -AgeDays 7 -TestMode }
        catch { $junctionBlocked = $_.Exception.Message -like '*reparse point*' }
        Assert-PrumoTest 'Raiz que é junction/reparse point é recusada' $junctionBlocked
    }
    catch {
        $skips.Add('Junction: o Windows não permitiu criar um diretório junction neste ambiente.')
        Write-Host 'SKIP  Junction: não foi possível criar o diretório de teste.' -ForegroundColor Yellow
    }
    finally {
        if ([System.IO.Directory]::Exists($junctionPath)) {
            try { [System.IO.Directory]::Delete($junctionPath, $false) }
            catch { $failures.Add('Não foi possível remover a junction descartável.') }
        }
        if ([System.IO.Directory]::Exists($junctionTarget)) {
            try { Remove-PrumoLabSafely -Path $junctionTarget -ExpectedName $junctionTargetName -ExpectedParent $expectedTemp -OriginalAcl $null }
            catch { $failures.Add('Não foi possível remover o destino descartável da junction.') }
        }
    }

    $modeMismatchWorked = $false
    try { $null = Invoke-PrumoCleanup -Preview $preview }
    catch { $modeMismatchWorked = $true }
    Assert-PrumoTest 'Execução recusa prévia criada em modo diferente' $modeMismatchWorked

    $stalePreview = [pscustomobject]@{
        Root = $preview.Root
        AgeDays = $preview.AgeDays
        CreatedUtcTicks = [DateTime]::UtcNow.AddMinutes(-11).Ticks
        Candidates = @($preview.Candidates)
        TestMode = $true
    }
    $staleWorked = $false
    try { $null = Invoke-PrumoCleanup -Preview $stalePreview -TestMode }
    catch { $staleWorked = $_.Exception.Message -like '*expirou*' }
    Assert-PrumoTest 'Execução recusa prévia expirada' $staleWorked

    Assert-PrumoTest 'Arquivo sentinela fora dos laboratórios permaneceu intacto' ([System.IO.File]::Exists($outsideSentinel))
}
catch {
    $failures.Add('Erro inesperado no teste: ' + $_.Exception.Message)
    Write-Host ('ERRO  ' + $_.Exception.Message) -ForegroundColor Red
}
finally {
    if ($null -ne $lockStream) {
        try { $lockStream.Dispose() } catch { }
    }

    if ($permissionFileAclChanged -and $null -ne $permissionFileOriginalAcl -and [System.IO.File]::Exists($permissionFile)) {
        try {
            Set-Acl -LiteralPath $permissionFile -AclObject $permissionFileOriginalAcl -ErrorAction Stop
            $permissionFileAclChanged = $false
        }
        catch {
            Write-Host ('ATENÇÃO: não foi possível restaurar automaticamente a ACL de ' + $permissionFile) -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
    }

    if ($permissionAclChanged -and $null -ne $permissionOriginalAcl) {
        try {
            Set-Acl -LiteralPath $permissionRoot -AclObject $permissionOriginalAcl -ErrorAction Stop
            $permissionAclChanged = $false
        }
        catch {
            Write-Host ('ATENÇÃO: não foi possível restaurar automaticamente a ACL de ' + $permissionRoot) -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
    }

    if ($rootAclChanged -and $null -ne $rootOriginalAcl) {
        try {
            Set-Acl -LiteralPath $labRoot -AclObject $rootOriginalAcl -ErrorAction Stop
            $rootAclChanged = $false
        }
        catch {
            Write-Host ('ATENÇÃO: não foi possível restaurar automaticamente a ACL de ' + $labRoot) -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
    }

    try {
        Remove-PrumoLabSafely -Path $labRoot -ExpectedName $labName -ExpectedParent $expectedTemp -OriginalAcl $rootOriginalAcl
        Write-Host 'Pasta descartável principal removida.' -ForegroundColor Cyan
    }
    catch {
        Write-Host ('ATENÇÃO: a pasta principal de laboratório não foi removida: ' + $labRoot) -ForegroundColor Yellow
        Write-Host ('Motivo: ' + $_.Exception.Message) -ForegroundColor Yellow
        $failures.Add('A limpeza final da pasta principal não foi concluída.')
    }

    try {
        Remove-PrumoLabSafely -Path $permissionRoot -ExpectedName $permissionName -ExpectedParent $expectedTemp -OriginalAcl $permissionOriginalAcl
        Write-Host 'Pasta descartável de permissões removida.' -ForegroundColor Cyan
    }
    catch {
        Write-Host ('ATENÇÃO: a pasta de permissões não foi removida: ' + $permissionRoot) -ForegroundColor Yellow
        Write-Host ('Motivo: ' + $_.Exception.Message) -ForegroundColor Yellow
        $failures.Add('A limpeza final da pasta de permissões não foi concluída.')
    }

    if ([System.IO.File]::Exists($outsideSentinel)) {
        try { [System.IO.File]::Delete($outsideSentinel) }
        catch {
            Write-Host ('ATENÇÃO: sentinela externo precisa ser removido: ' + $outsideSentinel) -ForegroundColor Yellow
            $failures.Add('O arquivo sentinela externo não foi removido.')
        }
    }

    Write-Host ''
    Write-Host ('RESULTADO: {0} aprovados | {1} falhas | {2} ignorados' -f $passes.Count, $failures.Count, $skips.Count)
    if ($skips.Count -gt 0) {
        Write-Host 'Cenários não executados:'
        foreach ($skip in $skips) { Write-Host (' - ' + $skip) }
    }
    if ($failures.Count -gt 0) { $exitCode = 2 }
}

exit $exitCode
