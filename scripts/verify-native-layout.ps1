[CmdletBinding()]
param([Parameter(Mandatory)][string] $PackagePath, [switch] $FabSource)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$resolved = (Resolve-Path -LiteralPath $PackagePath).Path.TrimEnd('\','/')
$files = @()
$directories = @()
if ([IO.Path]::GetExtension($resolved) -ieq '.zip') {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($resolved)
    try {
        $prefix = if ($FabSource) { 'GameProductionAIAssistant/' } else { '' }
        foreach ($entry in $zip.Entries) {
            $entryPath = $entry.FullName.Replace('\','/')
            if ($prefix -and !$entryPath.StartsWith($prefix, [StringComparison]::Ordinal)) {
                throw 'Fab archive must contain exactly one plugin folder.'
            }
            $relative = $entryPath.Substring($prefix.Length)
            if (!$relative) { continue }
            if ($relative -match '(^|/)\.\.(/|$)' -or $relative.StartsWith('/')) { throw 'Unsafe archive path.' }
            if ($entryPath.EndsWith('/')) { $directories += $relative.TrimEnd('/') }
            else { $files += $relative }
        }
        $filterEntry = $zip.Entries | Where-Object { $_.FullName.Replace('\','/') -eq ($prefix + 'Config/FilterPlugin.ini') } | Select-Object -First 1
        if (!$filterEntry) { throw 'Missing Config/FilterPlugin.ini.' }
        $reader = [IO.StreamReader]::new($filterEntry.Open())
        try { $filterText = $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
} else {
    $files = @(Get-ChildItem -LiteralPath $resolved -File -Recurse -Force | ForEach-Object {
        $_.FullName.Substring($resolved.Length + 1).Replace('\','/')
    })
    $directories = @(Get-ChildItem -LiteralPath $resolved -Directory -Recurse -Force | ForEach-Object {
        $_.FullName.Substring($resolved.Length + 1).Replace('\','/')
    })
    $filterText = Get-Content -LiteralPath (Join-Path $resolved 'Config/FilterPlugin.ini') -Raw
}
$patterns = @()
$inSection = $false
foreach ($raw in ($filterText -split '\r?\n')) {
    $line = ($raw -split ';', 2)[0].Trim()
    if (!$line) { continue }
    if ($line.StartsWith('[')) { $inSection = $line -ieq '[FilterPlugin]'; continue }
    if (!$inSection) { continue }
    $include = !$line.StartsWith('-')
    $line = $line.TrimStart('+','-').Replace('\','/')
    if (!$line.StartsWith('/') -or $line -match '(^|/)\.\.(/|$)') { throw 'Invalid FilterPlugin.ini path.' }
    $expression = [regex]::Escape($line.TrimStart('/')).Replace('\.\.\.', '.*').Replace('\*', '[^/]*').Replace('\?', '[^/]')
    $patterns += @{expression='^' + $expression + '$'; include=$include}
}
$standardRoots = @('Config', 'Content', 'Resources', 'Source', 'Binaries', 'Build')
foreach ($requiredDirectory in @('Config','Content','Resources','Source')) {
    if ($requiredDirectory -notin $directories -and !@($files | Where-Object {
        $_.StartsWith($requiredDirectory + '/', [StringComparison]::OrdinalIgnoreCase)
    }).Count) { throw "Missing standard plugin directory: $requiredDirectory" }
}
foreach ($relative in $files) {
    if ($FabSource -and $relative -match '^(LICENSE|LICENCE|COPYING|EULA)(\.[^/]*)?$') {
        throw "Fab package contains a product-wide license agreement: $relative"
    }
    if ($FabSource -and ($relative -match '^(Binaries|Build)/' -or ('GameProductionAIAssistant/' + $relative).Length -gt 170)) {
        throw "Fab source layout violation: $relative"
    }
    $rootName = ($relative -split '/', 2)[0]
    if ($relative -eq 'GameProductionAIAssistant.uplugin' -or $rootName -in $standardRoots) { continue }
    $covered = $false
    foreach ($pattern in $patterns) {
        if ($relative -imatch $pattern.expression) { $covered = $pattern.include }
    }
    if (!$covered) { throw "Additional plugin file is not included by FilterPlugin.ini: $relative" }
}
foreach ($rootName in @($directories | ForEach-Object { ($_ -split '/', 2)[0] } | Select-Object -Unique)) {
    if ($rootName -notin $standardRoots -and !@($files | Where-Object { $_.StartsWith($rootName + '/', [StringComparison]::OrdinalIgnoreCase) }).Count) {
        throw "Unused custom plugin folder: $rootName"
    }
}
Write-Host "PASS native layout and FilterPlugin coverage (Fab source: $FabSource)."
