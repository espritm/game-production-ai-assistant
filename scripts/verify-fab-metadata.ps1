[CmdletBinding()]
param(
    [string] $PluginDescriptor = (Join-Path (Split-Path -Parent $PSScriptRoot) 'plugin/GameProductionAIAssistant.uplugin'),
    [string] $TechnicalInformation = (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/fab/technical-information.txt'),
    [string] $PackagePath,
    [switch] $FabSource
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($PackagePath -and [IO.Path]::GetExtension($PackagePath) -ieq '.zip') {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $PackagePath).Path)
    try {
        $prefix = if ($FabSource) { 'GameProductionAIAssistant/' } else { '' }
        $entry = $zip.Entries | Where-Object { $_.FullName.Replace('\','/') -eq ($prefix + 'GameProductionAIAssistant.uplugin') } | Select-Object -First 1
        if (!$entry) { throw 'Missing packaged plugin descriptor.' }
        $reader = [IO.StreamReader]::new($entry.Open())
        try { $descriptor = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
} else {
    if ($PackagePath) { $PluginDescriptor = Join-Path $PackagePath 'GameProductionAIAssistant.uplugin' }
    $descriptor = Get-Content -LiteralPath $PluginDescriptor -Raw | ConvertFrom-Json
}
$text = Get-Content -LiteralPath $TechnicalInformation -Raw
foreach ($dependency in $descriptor.Plugins) {
    if ($dependency.Enabled -and $text -notmatch ('\b' + [regex]::Escape($dependency.Name) + '\b')) {
        throw "Fab technical information omits enabled plugin dependency: $($dependency.Name)"
    }
}
Write-Host 'PASS Fab technical information lists enabled plugin dependencies.'
