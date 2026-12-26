param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = [IO.Path]::GetFullPath((Join-Path $tempRoot ('jdg-env-test-' + [guid]::NewGuid().ToString('N'))))
if (-not $fixture.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Fixture invalide.' }
$utf8 = New-Object Text.UTF8Encoding($false)
function Assert-True([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Write-File([string]$Path, [string]$Content) { [IO.File]::WriteAllText($Path, $Content, $utf8) }

try {
    $project = Join-Path $fixture 'projet avec espaces'
    New-Item -ItemType Directory -Force -Path (Join-Path $project 'environnement/scripts'), (Join-Path $project 'environnement/docs'), (Join-Path $fixture 'source directory') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'jdgenest.ps1') -Destination $project
    $selected = Join-Path $fixture 'selected configuration.env'
    $explicit = Join-Path $fixture 'explicit configuration.env'
    foreach ($file in @($selected, $explicit, (Join-Path $project '.env'))) { Write-File $file "SITE_ENV=local`nSECRET_MODE=env`n" }
    Write-File (Join-Path $project 'environnement/docs/init.txt') "SYNTHETIC HELP`n"
    $site = @'
param([string]$Action,[string]$Config,[string]$Mode,[string]$ToolConfig)
foreach ($item in @('site',$Action,$Config,$Mode,$ToolConfig)) { [Console]::Out.Write([string]$item + [char]0) }
$global:LASTEXITCODE = 0
'@
    $artisan = @'
param([string]$Config,[AllowEmptyCollection()][string[]]$ArtisanArguments)
foreach ($item in (@('artisan',$Config) + @($ArtisanArguments))) { [Console]::Out.Write([string]$item + [char]0) }
$global:LASTEXITCODE = 0
'@
    $mock = @'
#!/usr/bin/env bash
printf '%s\0' "$@"
'@
    Write-File (Join-Path $project 'environnement/scripts/site.ps1') $site
    Write-File (Join-Path $project 'environnement/scripts/artisan.ps1') $artisan
    foreach ($name in 'init.sh','backup.sh','restore-isolated.sh','permissions.sh','migrate-legacy.sh') { Write-File (Join-Path $project "environnement/scripts/$name") $mock }
    $runner = @'
$arguments = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($env:JDG_ENV_TEST_INPUT,[Text.Encoding]::UTF8))
& (Join-Path $PSScriptRoot 'jdgenest.ps1') @arguments
exit $LASTEXITCODE
'@
    $runnerPath = Join-Path $project 'runner.ps1'
    Write-File $runnerPath $runner
    $powershell = (Get-Command powershell.exe -CommandType Application).Source
    $missing = Join-Path $fixture 'missing configuration.env'

    function Run([object[]]$Arguments, [AllowNull()][AllowEmptyString()][string]$Default = $selected) {
        $inputPath = Join-Path $fixture 'input.json'
        Write-File $inputPath (ConvertTo-Json -InputObject @($Arguments) -Depth 5 -Compress)
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $powershell
        $psi.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $runnerPath + '"'
        $psi.WorkingDirectory = $project
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.EnvironmentVariables['JDG_ENV_TEST_INPUT'] = $inputPath
        $psi.EnvironmentVariables.Remove('JDGENEST_ENV_FILE')
        if ($null -ne $Default) { $psi.EnvironmentVariables['JDGENEST_ENV_FILE'] = $Default }
        $process = [Diagnostics.Process]::Start($psi)
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEnd()
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        return @{ Exit = $process.ExitCode; Items = @($stdout -split [char]0); Stdout = $stdout; Stderr = $stderr }
    }
    function Has($Result,[string]$Wanted) { Assert-True ($Result.Items -ccontains $Wanted) "Argument absent : $Wanted. $($Result.Stderr)" }
    function Lacks($Result,[string]$Denied) { Assert-True ($Result.Items -cnotcontains $Denied) 'Argument inattendu.' }
    function Ok($Result) { Assert-True ($Result.Exit -eq 0) "Commande simulee en echec : $($Result.Stderr)" }
    $selectedUnix = $selected.Replace('\','/')
    $explicitUnix = $explicit.Replace('\','/')
    $source = Join-Path $fixture 'source directory'
    $archive = Join-Path $fixture 'archive'

    $r = Run @('status'); Ok $r; Has $r $selected
    $r = Run @('status',$explicit); Ok $r; Has $r $explicit; Lacks $r $selected
    $r = Run @('node','start'); Ok $r; Has $r $selected
    $r = Run @('node','start',$explicit); Ok $r; Has $r $explicit; Lacks $r $selected
    $r = Run @('update','--check'); Ok $r; Has $r $selected
    $r = Run @('update','--check',$explicit); Ok $r; Has $r $explicit; Lacks $r $selected
    $r = Run @('init','--check'); Ok $r; Has $r $selectedUnix
    $r = Run @('init','--check',$explicit); Ok $r; Has $r $explicitUnix; Lacks $r $selectedUnix
    $r = Run @('init','--from-dir',$source); Ok $r; Has $r ($source.Replace('\','/')); Has $r $selectedUnix
    $r = Run @('init','--import-laravel',$explicit); Ok $r; Has $r $explicitUnix; Lacks $r $selectedUnix
    $r = Run @('init','--help') $missing; Ok $r; Assert-True ($r.Stdout -match 'SYNTHETIC HELP') 'Aide init indisponible.'
    $r = Run @('backup','--db',$archive); Ok $r; Has $r $selectedUnix; Has $r '--db'; Has $r ($archive.Replace('\','/'))
    $r = Run @('backup','--env-file',$explicit,'--db',$archive); Ok $r; Has $r $explicitUnix; Lacks $r $selectedUnix
    $r = Run @('restore','--all',$archive); Ok $r; Has $r $selectedUnix; Has $r '--all'
    $r = Run @('permissions','fix'); Ok $r; Has $r $selectedUnix
    $r = Run @('permissions','fix','--env-file',$explicit); Ok $r; Has $r $explicitUnix; Lacks $r $selectedUnix
    $r = Run @('migrate-legacy',(Join-Path $fixture 'input.sql'),(Join-Path $fixture 'images'),(Join-Path $fixture 'storage'),$archive); Ok $r; Has $r $selectedUnix
    $r = Run @('artisan','route:list','--path=deux mots'); Ok $r; Has $r $selected; Has $r '--path=deux mots'
    $r = Run @('artisan','--env-file',$explicit,'route:list'); Ok $r; Has $r $explicit; Lacks $r $selected
    $r = Run @('artisan','list') ''; Ok $r; Lacks $r $selected
    $r = Run @('artisan','--env-file',$explicit,'list') $missing; Ok $r; Has $r $explicit
    $r = Run @('artisan','list') $missing; Assert-True ($r.Exit -ne 0) 'Configuration selectionnee absente acceptee.'
    Write-Output 'JDGENEST_ENV_FILE : tests PowerShell synthetiques reussis.'
} finally {
    if (Test-Path -LiteralPath $fixture) {
        $resolved = (Resolve-Path -LiteralPath $fixture).Path
        if (-not $resolved.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $resolved) -notlike 'jdg-env-test-*') { throw 'Nettoyage refuse.' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
