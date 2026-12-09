[CmdletBinding()]
param(
    [string] $PluginDescriptor = (Join-Path (Split-Path -Parent $PSScriptRoot) 'plugin/GameProductionAIAssistant.uplugin'),
    [string] $TechnicalInformation = (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs/fab/technical-information.txt')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$descriptor = Get-Content -LiteralPath $PluginDescriptor -Raw | ConvertFrom-Json
$text = Get-Content -LiteralPath $TechnicalInformation -Raw
foreach ($dependency in $descriptor.Plugins) {
    if ($dependency.Enabled -and $text -notmatch ('\b' + [regex]::Escape($dependency.Name) + '\b')) {
        throw "Fab technical information omits enabled plugin dependency: $($dependency.Name)"
    }
}
Write-Host 'PASS Fab technical information lists enabled plugin dependencies.'
