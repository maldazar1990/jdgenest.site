$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'site.ps1'
$tokensFound = $null
$errorsFound = $null
$tree = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref]$tokensFound, [ref]$errorsFound)
if ($errorsFound.Count) { throw 'Syntaxe PowerShell invalide.' }
$function = $tree.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-PublishedPair' }, $true)
if (-not $function) { throw 'Fonction de téléchargement absente.' }
Invoke-Expression $function.Extent.Text
$compose = @('compose')
$revision = 'a' * 40
$script:pulls = @()
$script:invalidWeb = $false
$script:missingWeb = $false
$script:architecture = 'x86_64'
function git {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'branch') { return 'dev' }
    if ($args[0] -eq 'remote') { return 'https://github.com/Example/Project.git' }
    throw 'Appel Git inattendu.'
}
function docker {
    $global:LASTEXITCODE = 0
    $joined = $args -join ' '
    if ($joined -eq 'compose config --environment') { return 'RELEASE=dev' }
    if ($joined -like 'info *') { return $script:architecture }
    if ($joined -like 'pull *') {
        $script:pulls += $args[-1]
        if ($script:missingWeb -and $joined -like '*-web:*') { $global:LASTEXITCODE = 1 }
        return
    }
    if ($joined -like 'image inspect *') {
        $arch = if ($script:architecture -eq 'aarch64') { 'arm64' } else { 'amd64' }
        $imageRevision = if ($script:invalidWeb -and $joined -like '*-web:*') { 'b' * 40 } else { $revision }
        return ConvertTo-Json -Depth 5 @(@{ Os = 'linux'; Architecture = $arch; Id = "sha256:$('c' * 64)"; Config = @{ Labels = @{ 'org.opencontainers.image.revision' = $imageRevision } } })
    }
    throw 'Appel Docker inattendu.'
}
$pair = Get-PublishedPair $revision
if ($pair.site -ne "sha256:$('c' * 64)" -or $pair.web -ne $pair.site) { throw 'Paire incorrecte.' }
if ($script:pulls.Count -ne 2 -or $script:pulls[0] -ne "ghcr.io/example/project-site:dev-$revision" -or $script:pulls[1] -ne "ghcr.io/example/project-web:dev-$revision") { throw 'Références publiées incorrectes.' }
$tools = Get-PublishedPair $revision @('node','composer')
if ($tools.Count -ne 2 -or $script:pulls[-2] -ne "ghcr.io/example/project-node:dev-$revision" -or $script:pulls[-1] -ne "ghcr.io/example/project-composer:dev-$revision") { throw 'Références des outils incorrectes.' }
$script:architecture = 'aarch64'
$pair = Get-PublishedPair $revision
if ($pair.Count -ne 2) { throw 'Paire ARM64 incorrecte.' }
$script:invalidWeb = $true
$rejected = $false
try { $null = Get-PublishedPair $revision } catch { $rejected = $true }
if (-not $rejected) { throw 'Une mauvaise révision doit être refusée.' }
$script:invalidWeb = $false
$script:missingWeb = $true
$rejected = $false
try { $null = Get-PublishedPair $revision } catch { $rejected = $true }
if (-not $rejected) { throw 'Une image manquante doit être refusée.' }
$script:missingWeb = $false
$script:architecture = 'armv7'
$rejected = $false
try { $null = Get-PublishedPair $revision } catch { $rejected = $true }
if (-not $rejected) { throw 'Une architecture non prise en charge doit être refusée.' }
'OK : AMD64, ARM64 et rejets simulés.'
