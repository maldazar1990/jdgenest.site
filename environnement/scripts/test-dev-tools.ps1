$ErrorActionPreference = 'Stop'
$tokens = $null
$parseErrors = $null
$tree = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'site.ps1'), [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw 'Syntaxe PowerShell invalide.' }
$guard = $tree.Find({ param($item) $item -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $item.Name -eq 'Assert-DevVendorUnused' }, $true)
if (-not $guard) { throw 'Garde vendor introuvable.' }
Invoke-Expression $guard.Extent.Text
$script:volumeExists = $false
$script:inUse = $false
function docker {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'volume' -and $args[1] -eq 'ls') {
        if ($script:volumeExists) { return 'synthetic_dev_vendor' }
        return
    }
    if ($args[0] -eq 'ps') {
        if ($script:inUse) { return 'synthetic-container' }
        return
    }
    throw 'Commande Docker inattendue.'
}
Assert-DevVendorUnused
$script:volumeExists = $true
Assert-DevVendorUnused
$script:inUse = $true
$rejected = $false
try { Assert-DevVendorUnused } catch { $rejected = $true }
if (-not $rejected) { throw 'Un volume utilisé doit empêcher la modification.' }
Write-Output 'OK : volume DEV absent, libre et utilisé simulés.'
