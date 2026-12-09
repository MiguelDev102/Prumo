Set-StrictMode -Version 2.0

function ConvertTo-PrumoNormalizedPath {
    param([Parameter(Mandatory = $true)][string]$Path)

    $full = [System.IO.Path]::GetFullPath($Path)
    return $full.TrimEnd([char[]]@('\','/'))
}

function Resolve-PrumoCleanupRoot {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [switch]$TestMode
    )

    # The normal cleaner is intentionally restricted to the current user's
    # LocalAppData\Temp. It does not clean Windows\Temp or arbitrary paths.
    $expectedTemp = ConvertTo-PrumoNormalizedPath (Join-Path $env:LOCALAPPDATA 'Temp')
    $provided = ConvertTo-PrumoNormalizedPath $Root

    if ($TestMode) {
        $parent = ConvertTo-PrumoNormalizedPath ([System.IO.Path]::GetDirectoryName($provided))
        $leaf = [System.IO.Path]::GetFileName($provided)
        if (-not [string]::Equals($parent, $expectedTemp, [System.StringComparison]::OrdinalIgnoreCase) -or
            -not $leaf.StartsWith('Prumo-Lab-', [System.StringComparison]::OrdinalIgnoreCase) -or
            [string]::Equals($provided, $expectedTemp, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw 'Modo de teste aceita somente uma pasta Prumo-Lab-* criada diretamente dentro da TEMP local.'
        }
    }
    elseif (-not [string]::Equals($provided, $expectedTemp, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'Limpeza bloqueada: a única raiz permitida é a pasta Temp local da conta atual.'
    }

    if (-not [System.IO.Directory]::Exists($provided)) {
        throw 'A pasta autorizada não existe ou não pode ser acessada.'
    }

    $rootItem = Get-Item -LiteralPath $provided -Force -ErrorAction Stop
    if (($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'A pasta autorizada é um link/reparse point; ela não será examinada.'
    }

    return $provided
}

function Get-PrumoSpecialAttributeReason {
    param([Parameter(Mandatory = $true)][int]$Attributes)

    # Only ordinary file attributes are eligible. Anything else is treated
    # as special/unknown and skipped; this is a whitelist, not a blacklist.
    $archive = [int][System.IO.FileAttributes]::Archive
    $normal = [int][System.IO.FileAttributes]::Normal
    $allowedMask = $archive -bor $normal
    $unexpectedMask = $Attributes -band (-bnot $allowedMask)
    $hasOrdinaryState = ($Attributes -eq $archive) -or ($Attributes -eq $normal)

    if ($hasOrdinaryState) {
        return $null
    }

    $definitions = @(
        @{ Mask = 1; Label = 'somente leitura' },
        @{ Mask = 2; Label = 'oculto' },
        @{ Mask = 4; Label = 'sistema' },
        @{ Mask = 64; Label = 'dispositivo' },
        @{ Mask = 256; Label = 'temporário especial' },
        @{ Mask = 512; Label = 'arquivo esparso' },
        @{ Mask = 1024; Label = 'link/reparse point' },
        @{ Mask = 2048; Label = 'compactado' },
        @{ Mask = 4096; Label = 'offline' },
        @{ Mask = 8192; Label = 'não indexado' },
        @{ Mask = 16384; Label = 'criptografado' },
        @{ Mask = 32768; Label = 'fluxo de integridade' },
        @{ Mask = 65536; Label = 'atributo virtual' },
        @{ Mask = 131072; Label = 'proteção de scrub' },
        @{ Mask = 262144; Label = 'recall sob demanda' },
        @{ Mask = 524288; Label = 'fixado em nuvem' },
        @{ Mask = 1048576; Label = 'não fixado em nuvem' },
        @{ Mask = 4194304; Label = 'recall de dados sob demanda' }
    )

    $labels = New-Object 'System.Collections.Generic.List[string]'
    $knownMask = 0
    foreach ($definition in $definitions) {
        $knownMask = $knownMask -bor [int]$definition.Mask
        if (($unexpectedMask -band [int]$definition.Mask) -ne 0) {
            $labels.Add([string]$definition.Label)
        }
    }

    $unknownMask = $unexpectedMask -band (-bnot $knownMask)
    if ($unknownMask -ne 0 -or -not $hasOrdinaryState) {
        $labels.Add(('bits desconhecidos/estado incomum: 0x{0:X8}' -f $unexpectedMask))
    }
    if ($labels.Count -eq 0) { $labels.Add('estado de arquivo não reconhecido') }

    return ('atributo especial: ' + ($labels -join ', '))
}

function Get-PrumoCleanupPreview {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [ValidateRange(1, 365)][int]$AgeDays = 7,
        [switch]$TestMode
    )

    $normalizedRoot = Resolve-PrumoCleanupRoot -Root $Root -TestMode:$TestMode
    $cutoffUtc = [DateTime]::UtcNow.AddDays(-$AgeDays)
    $candidates = New-Object 'System.Collections.Generic.List[object]'
    $skipped = New-Object 'System.Collections.Generic.List[object]'

    # Only Archive or the standalone Normal attribute are accepted.
    # All other known or unknown attribute bits are conservatively excluded.

    try {
        # TopDirectoryOnly is intentional: subfolders are never traversed.
        $items = @(Get-ChildItem -LiteralPath $normalizedRoot -File -Force -ErrorAction Stop)
    }
    catch {
        return [pscustomobject]@{
            Root = $normalizedRoot
            AgeDays = $AgeDays
            CreatedUtcTicks = [DateTime]::UtcNow.Ticks
            CandidateCount = 0
            CandidateBytes = [int64]0
            Candidates = @()
            Skipped = @()
            EnumerationError = $_.Exception.Message
            TestMode = [bool]$TestMode
        }
    }

    [int64]$totalBytes = 0
    foreach ($item in $items) {
        try {
            $attributes = [int]$item.Attributes
            $attributeReason = Get-PrumoSpecialAttributeReason -Attributes $attributes
            if (-not [string]::IsNullOrWhiteSpace([string]$attributeReason)) {
                $skipped.Add([pscustomobject]@{ Name = $item.Name; Reason = $attributeReason })
                continue
            }

            $parent = ConvertTo-PrumoNormalizedPath ([System.IO.Path]::GetDirectoryName($item.FullName))
            if (-not [string]::Equals($parent, $normalizedRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
                $skipped.Add([pscustomobject]@{ Name = $item.Name; Reason = 'arquivo fora da raiz autorizada' })
                continue
            }

            if ($item.LastWriteTimeUtc -ge $cutoffUtc) { continue }

            $candidates.Add([pscustomobject]@{
                Name = $item.Name
                FullName = [System.IO.Path]::GetFullPath($item.FullName)
                Length = [int64]$item.Length
                LastWriteTimeUtcTicks = [int64]$item.LastWriteTimeUtc.Ticks
                Attributes = [int]$attributes
            })
            $totalBytes += [int64]$item.Length
        }
        catch {
            $skipped.Add([pscustomobject]@{ Name = $item.Name; Reason = ('falha ao ler metadados: ' + $_.Exception.Message) })
        }
    }

    return [pscustomobject]@{
        Root = $normalizedRoot
        AgeDays = $AgeDays
        CreatedUtcTicks = [DateTime]::UtcNow.Ticks
        CandidateCount = $candidates.Count
        CandidateBytes = $totalBytes
        Candidates = @($candidates.ToArray())
        Skipped = @($skipped.ToArray())
        EnumerationError = $null
        TestMode = [bool]$TestMode
    }
}

function Invoke-PrumoCleanup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Preview,
        [switch]$TestMode
    )

    if ($null -eq $Preview -or $null -eq $Preview.Candidates) {
        throw 'Prévia inválida ou incompleta.'
    }
    if ([bool]$Preview.TestMode -ne [bool]$TestMode) {
        throw 'O modo de execução não corresponde ao modo usado para criar a prévia.'
    }

    $normalizedRoot = Resolve-PrumoCleanupRoot -Root ([string]$Preview.Root) -TestMode:$TestMode
    if (-not [string]::Equals(
        (ConvertTo-PrumoNormalizedPath ([string]$Preview.Root)),
        $normalizedRoot,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw 'A raiz da prévia não corresponde à raiz autorizada.'
    }

    $ageDays = [int]$Preview.AgeDays
    if ($ageDays -lt 1 -or $ageDays -gt 365) { throw 'A idade da prévia é inválida.' }

    $ageTicks = [DateTime]::UtcNow.Ticks - [int64]$Preview.CreatedUtcTicks
    if ($ageTicks -lt 0 -or $ageTicks -gt [TimeSpan]::FromMinutes(10).Ticks) {
        throw 'A prévia expirou. Gere uma nova prévia antes de confirmar a limpeza.'
    }

    $cutoffUtc = [DateTime]::UtcNow.AddDays(-$ageDays)
    $removed = New-Object 'System.Collections.Generic.List[object]'
    $skipped = New-Object 'System.Collections.Generic.List[object]'
    [int64]$bytesRemoved = 0

    foreach ($candidate in @($Preview.Candidates)) {
        $stream = $null
        $name = [string]$candidate.Name
        try {
            if ([string]::IsNullOrWhiteSpace($name) -or
                $name -ne [System.IO.Path]::GetFileName($name) -or
                $name -eq '.' -or $name -eq '..') {
                throw 'nome de arquivo inválido na prévia'
            }

            $currentPath = [System.IO.Path]::GetFullPath([string]$candidate.FullName)
            $parent = ConvertTo-PrumoNormalizedPath ([System.IO.Path]::GetDirectoryName($currentPath))
            if (-not [string]::Equals($parent, $normalizedRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
                -not [string]::Equals([System.IO.Path]::GetFileName($currentPath), $name, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw 'caminho fora da raiz autorizada'
            }

            if (-not [System.IO.File]::Exists($currentPath)) {
                $skipped.Add([pscustomobject]@{ Name = $name; Reason = 'arquivo desapareceu depois da prévia' })
                continue
            }

            $current = Get-Item -LiteralPath $currentPath -Force -ErrorAction Stop
            $attributes = [int]$current.Attributes
            $attributeReason = Get-PrumoSpecialAttributeReason -Attributes $attributes

            if ($current.PSIsContainer -or
                -not [string]::IsNullOrWhiteSpace([string]$attributeReason) -or
                $attributes -ne [int]$candidate.Attributes -or
                [int64]$current.Length -ne [int64]$candidate.Length -or
                [int64]$current.LastWriteTimeUtc.Ticks -ne [int64]$candidate.LastWriteTimeUtcTicks -or
                $current.LastWriteTimeUtc -ge $cutoffUtc) {
                $skipped.Add([pscustomobject]@{ Name = $name; Reason = 'arquivo ou atributos mudaram desde a prévia; ignorado' })
                continue
            }

            # An exclusive handle rejects files currently opened by another
            # process. The handle is closed immediately before deletion.
            $stream = [System.IO.File]::Open(
                $currentPath,
                [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read,
                [System.IO.FileShare]::None
            )
            $stream.Dispose()
            $stream = $null

            [System.IO.File]::Delete($currentPath)
            if ([System.IO.File]::Exists($currentPath)) {
                throw 'o Windows não confirmou a remoção'
            }

            $removed.Add([pscustomobject]@{ Name = $name; Bytes = [int64]$candidate.Length })
            $bytesRemoved += [int64]$candidate.Length
        }
        catch [System.UnauthorizedAccessException] {
            $skipped.Add([pscustomobject]@{ Name = $name; Reason = 'sem permissão de leitura ou exclusão' })
        }
        catch [System.Security.SecurityException] {
            $skipped.Add([pscustomobject]@{ Name = $name; Reason = 'bloqueado pela política de permissões' })
        }
        catch [System.IO.IOException] {
            $skipped.Add([pscustomobject]@{ Name = $name; Reason = 'arquivo em uso/bloqueado ou falha de entrada/saída' })
        }
        catch {
            $skipped.Add([pscustomobject]@{ Name = $name; Reason = ('falha segura: ' + $_.Exception.Message) })
        }
        finally {
            if ($null -ne $stream) {
                try { $stream.Dispose() } catch { }
            }
        }
    }

    return [pscustomobject]@{
        Root = $normalizedRoot
        RemovedCount = $removed.Count
        RemovedBytes = $bytesRemoved
        SkippedCount = $skipped.Count
        Removed = @($removed.ToArray())
        Skipped = @($skipped.ToArray())
    }
}

Export-ModuleMember -Function Get-PrumoCleanupPreview, Invoke-PrumoCleanup
