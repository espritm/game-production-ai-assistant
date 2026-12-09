$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$fixture = Join-Path $root ('.gpaa/fab-compliance-tests/' + [guid]::NewGuid().ToString('N'))
$plugin = Join-Path $fixture 'GameProductionAIAssistant'
New-Item -ItemType Directory -Force -Path $plugin | Out-Null
foreach ($directory in @('Config','Content','Resources','Source/ThirdParty/Example','Docs')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $plugin $directory) | Out-Null
}
$filter = Join-Path $plugin 'Config/FilterPlugin.ini'
$descriptor = Join-Path $plugin 'GameProductionAIAssistant.uplugin'
$technical = Join-Path $fixture 'technical.txt'
'{"Plugins":[{"Name":"SQLiteCore","Enabled":true}]}' | Set-Content $descriptor
'Required engine plugin: SQLiteCore. No separate SQLite installation.' | Set-Content $technical
'Third-party license fixture' | Set-Content (Join-Path $plugin 'Source/ThirdParty/Example/LICENSE')
'User guide fixture' | Set-Content (Join-Path $plugin 'Docs/guide.txt')
"[FilterPlugin]`n/Docs/..." | Set-Content $filter
$layout = Join-Path $root 'scripts/verify-native-layout.ps1'
$metadata = Join-Path $root 'scripts/verify-fab-metadata.ps1'
function Expect-Rejection([scriptblock] $Action, [string] $Pattern) {
    $rejected = $false
    try { & $Action } catch {
        if ($_.Exception.Message -notlike $Pattern) { throw }
        $rejected = $true
    }
    if (!$rejected) { throw "Invalid Fab fixture was accepted: $Pattern" }
}
& $layout -PackagePath $plugin -FabSource
& $metadata -PluginDescriptor $descriptor -TechnicalInformation $technical
# Reproduce all three TRC failures without downloading/building the plugin.
'Own license fixture' | Set-Content (Join-Path $plugin 'LICENSE')
Expect-Rejection { & $layout -PackagePath $plugin -FabSource } '*product-wide license*'
Expect-Rejection { & $layout -PackagePath $plugin } '*not included by FilterPlugin.ini: LICENSE*'
Add-Content -LiteralPath $filter -Value '/LICENSE'
& $layout -PackagePath $plugin
Remove-Item -LiteralPath (Join-Path $plugin 'LICENSE')
'No declared dependencies' | Set-Content $technical
Expect-Rejection { & $metadata -PluginDescriptor $descriptor -TechnicalInformation $technical } '*omits enabled plugin dependency: SQLiteCore*'
'SQLiteCore is required' | Set-Content $technical
'{"Plugins":[{"Name":"SQLiteCore","Enabled":true},{"Name":"OtherRequired","Enabled":true}]}' | Set-Content $descriptor
Expect-Rejection { & $metadata -PluginDescriptor $descriptor -TechnicalInformation $technical } '*OtherRequired*'
'{"Plugins":[{"Name":"SQLiteCore","Enabled":true},{"Name":"OptionalDisabled","Enabled":false}]}' | Set-Content $descriptor
& $metadata -PluginDescriptor $descriptor -TechnicalInformation $technical
# A file added to an already declared custom directory must be covered too.
"[FilterPlugin]`n/Docs/guide.txt" | Set-Content $filter
'Unfiltered extra fixture' | Set-Content (Join-Path $plugin 'Docs/new-file.txt')
Expect-Rejection { & $layout -PackagePath $plugin -FabSource } '*not included by FilterPlugin.ini: Docs/new-file.txt*'
"[FilterPlugin]`n/Docs/...`n-/Docs/new-file.txt" | Set-Content $filter
Expect-Rejection { & $layout -PackagePath $plugin -FabSource } '*not included by FilterPlugin.ini: Docs/new-file.txt*'
"[FilterPlugin]`n/Docs/..." | Set-Content $filter
& $layout -PackagePath $plugin -FabSource
# Validate the exact ZIP representation, including its single plugin prefix.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $fixture 'FabSource.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($plugin, $zip, [IO.Compression.CompressionLevel]::Optimal, $true)
& $layout -PackagePath $zip -FabSource
& $metadata -PackagePath $zip -FabSource -TechnicalInformation $technical
$archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Update)
try {
    $oldEntry = $archive.Entries | Where-Object { $_.FullName.Replace('\','/') -eq 'GameProductionAIAssistant/GameProductionAIAssistant.uplugin' } | Select-Object -First 1
    $oldEntry.Delete()
    $entry = $archive.CreateEntry('GameProductionAIAssistant/GameProductionAIAssistant.uplugin')
    $writer = [IO.StreamWriter]::new($entry.Open())
    try { $writer.Write('{"Plugins":[{"Name":"PackagedOnlyDependency","Enabled":true}]}') } finally { $writer.Dispose() }
} finally { $archive.Dispose() }
Expect-Rejection { & $metadata -PackagePath $zip -FabSource -TechnicalInformation $technical } '*PackagedOnlyDependency*'
$archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Update)
try { $null = $archive.CreateEntry('GameProductionAIAssistant/LICENSE') } finally { $archive.Dispose() }
Expect-Rejection { & $layout -PackagePath $zip -FabSource } '*product-wide license*'
& $metadata
Write-Host 'PASS Fab compliance regressions: SQLiteCore/added dependency, root license, filter coverage/exclusion and ZIP policy.'
