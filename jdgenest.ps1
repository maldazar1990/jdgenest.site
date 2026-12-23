param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Arguments)
$ErrorActionPreference = 'Stop'
if ($null -eq $Arguments -or $Arguments.Count -eq 0) { $Arguments = @('help') }
if ($Arguments.Count -eq 1 -and $Arguments[0] -in '--help','-h') { $Arguments = @('help') }
if ($Arguments[0] -eq 'migrate-legacy') {
    $rest = @($Arguments | Select-Object -Skip 1)
    if ($rest.Count -ne 6 -or $rest[0] -ne '--env-file') { throw 'Usage : jdgenest migrate-legacy --env-file FICHIER SQL IMAGES STORAGE NOUVEAU_DOSSIER' }
    $paths = @($rest | Select-Object -Skip 1 | ForEach-Object { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($_).Replace('\','/') })
    $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    if (-not (Test-Path -LiteralPath $bash -PathType Leaf)) { throw 'Git Bash est requis.' }
    & $bash (Join-Path $PSScriptRoot 'environnement/scripts/migrate-legacy.sh').Replace('\','/') @paths
    exit $LASTEXITCODE
}
if ($Arguments[0] -in 'backup','restore') {
    $action = $Arguments[0]
    $rest = @($Arguments | Select-Object -Skip 1)
    $settings = Join-Path $PSScriptRoot '.env'
    $mode = @('--windows-dev')
    if ($rest.Count -gt 0 -and $rest[0] -eq '--env-file') {
        if ($rest.Count -lt 2) { throw 'Usage : jdgenest backup|restore [--env-file FICHIER] DOSSIER' }
        $settings = (Resolve-Path -LiteralPath $rest[1]).Path
        $rest = @($rest | Select-Object -Skip 2)
        $mode = @()
    }
    $scope = '--all'
    if ($rest.Count -gt 0 -and $rest[0] -in '--db','--files','--all') {
        $scope = $rest[0]
        $rest = @($rest | Select-Object -Skip 1)
    }
    if ($rest.Count -ne 1 -or $rest[0].StartsWith('--')) { throw 'Usage : jdgenest backup|restore [--env-file FICHIER] [--db|--files|--all] DOSSIER' }
    if (-not (Test-Path -LiteralPath $settings -PathType Leaf)) { throw 'Fichier de configuration introuvable.' }
    $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    if (-not (Test-Path -LiteralPath $bash -PathType Leaf)) { throw 'Git Bash est requis pour la sauvegarde et la restauration sous Windows.' }
    $script = if ($action -eq 'backup') { 'backup.sh' } else { 'restore-isolated.sh' }
    $destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($rest[0])
    & $bash (Join-Path $PSScriptRoot "environnement/scripts/$script").Replace('\','/') @mode $scope $settings.Replace('\','/') $destination.Replace('\','/')
    exit $LASTEXITCODE
}
if ($Arguments.Count -gt 0 -and $Arguments[0] -eq 'artisan') {
    $artisanArgs = @($Arguments | Select-Object -Skip 1)
    $compose = @('compose','--project-directory',$PSScriptRoot)
    if ($artisanArgs.Count -gt 0 -and $artisanArgs[0] -eq '--env-file') {
        if ($artisanArgs.Count -lt 2) { Write-Error 'Usage : jdgenest artisan --env-file FICHIER [arguments Artisan]'; exit 64 }
        $config = (Resolve-Path -LiteralPath $artisanArgs[1] -ErrorAction Stop).Path
        $artisanArgs = @($artisanArgs | Select-Object -Skip 2)
        $compose += @('--env-file',$config,'-f',(Join-Path $PSScriptRoot 'docker-compose.yml'))
    } else {
        $compose += @('--env-file',(Join-Path $PSScriptRoot 'environnement/config/dev.defaults'))
        $envFile = Join-Path $PSScriptRoot '.env'
        if (Test-Path -LiteralPath $envFile -PathType Leaf) { $compose += @('--env-file',$envFile) }
        $compose += @('-p','jdgenest-dev','-f',(Join-Path $PSScriptRoot 'docker-compose.yml'),'-f',(Join-Path $PSScriptRoot 'environnement/dev.yml'))
    }
    $compose += 'exec'
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { $compose += '-T' }
    & docker @compose site sh /usr/local/bin/site-start php artisan @artisanArgs
    exit $LASTEXITCODE
}
if ($Arguments.Count -gt 0 -and $Arguments[0] -eq 'init') {
    if ($Arguments.Count -ge 2 -and $Arguments[1] -in '--fresh','--migration') {
        if ($Arguments.Count -ne 3) { throw 'Usage : jdgenest init --fresh|--migration FICHIER_SERVEUR' }
        $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
        $settings = (Resolve-Path -LiteralPath $Arguments[2]).Path.Replace('\','/')
        & $bash (Join-Path $PSScriptRoot 'environnement/scripts/init.sh').Replace('\','/') $Arguments[1] $settings
        exit $LASTEXITCODE
    }
    if ($Arguments.Count -gt 2) { Write-Error 'Usage : jdgenest init [FICHIER]'; exit 64 }
    if ($Arguments.Count -eq 2) { & (Join-Path $PSScriptRoot 'environnement/init.ps1') $Arguments[1] }
    else { & (Join-Path $PSScriptRoot 'environnement/init.ps1') }
    exit $LASTEXITCODE
}
& (Join-Path $PSScriptRoot 'environnement/site.ps1') @Arguments
exit $LASTEXITCODE
