param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Arguments)
$ErrorActionPreference = 'Stop'
if ($null -eq $Arguments -or $Arguments.Count -eq 0) { $Arguments = @('help') }
if ($Arguments.Count -eq 1 -and $Arguments[0] -in '--help','-h') { $Arguments = @('help') }
# The session default is equivalent to an explicit configuration. Never replace
# a file explicitly supplied to the command.
$defaultConfig = [Environment]::GetEnvironmentVariable('JDGENEST_ENV_FILE', 'Process')
if (-not [string]::IsNullOrEmpty($defaultConfig)) {
    $action = $Arguments[0]
    if ($action -in 'artisan','backup','restore' -and ($Arguments.Count -lt 2 -or $Arguments[1] -ne '--env-file')) {
        $Arguments = @($action, '--env-file', $defaultConfig) + @($Arguments | Select-Object -Skip 1)
    } elseif ($action -eq 'permissions' -and $Arguments.Count -eq 2 -and $Arguments[1] -eq 'fix') {
        $Arguments += @('--env-file', $defaultConfig)
    } elseif ($action -eq 'migrate-legacy' -and $Arguments.Count -eq 5 -and $Arguments[1] -ne '--env-file') {
        $Arguments = @($action, '--env-file', $defaultConfig) + @($Arguments | Select-Object -Skip 1)
    } elseif ($action -eq 'init') {
        if ($Arguments.Count -eq 1 -or
            ($Arguments.Count -eq 2 -and $Arguments[1] -in '--fresh','--migration','--check','--check-only','--secrets','--manual','--from-env','--non-interactive') -or
            ($Arguments.Count -eq 3 -and $Arguments[1] -eq '--from-dir')) { $Arguments += $defaultConfig }
    } elseif ($action -in 'update','rollback') {
        if ($Arguments.Count -eq 1 -or ($Arguments.Count -eq 2 -and $Arguments[1].StartsWith('--'))) { $Arguments += $defaultConfig }
    } elseif ($action -in 'node','composer') {
        if ($Arguments.Count -eq 2) { $Arguments += $defaultConfig }
    } elseif ($Arguments.Count -eq 1) {
        $Arguments += $defaultConfig
    }
}
if ($Arguments[0] -eq 'permissions') {
    if ($Arguments.Count -lt 2 -or $Arguments[1] -ne 'fix') { throw 'Usage : jdgenest permissions fix [--env-file FICHIER]' }
    $settings = Join-Path $PSScriptRoot '.env'
    $mode = @('--windows-dev')
    if ($Arguments.Count -eq 4 -and $Arguments[2] -eq '--env-file') {
        $settings = (Resolve-Path -LiteralPath $Arguments[3]).Path
        $mode = @()
    } elseif ($Arguments.Count -ne 2) { throw 'Usage : jdgenest permissions fix [--env-file FICHIER]' }
    if (-not (Test-Path -LiteralPath $settings -PathType Leaf)) { throw 'Fichier de configuration introuvable.' }
    $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    if (-not (Test-Path -LiteralPath $bash -PathType Leaf)) { throw 'Git Bash est requis.' }
    & $bash (Join-Path $PSScriptRoot 'environnement/scripts/permissions.sh').Replace('\','/') @mode $settings.Replace('\','/')
    exit $LASTEXITCODE
}
if ($Arguments[0] -in 'update','rollback') {
    $action = $Arguments[0]
    $rest = @($Arguments | Select-Object -Skip 1)
    $mode = 'default'
    if ($rest.Count -and $rest[0].StartsWith('--')) {
        $mode = $rest[0].Substring(2)
        $rest = @($rest | Select-Object -Skip 1)
    }
    if ($rest.Count -gt 1 -or ($rest.Count -and $rest[0].StartsWith('-'))) {
        throw 'Usage : jdgenest update [--check|--full|--assets|--composer] [FICHIER] ou rollback --confirm-compatible [FICHIER]'
    }
    $options = @{ Action = $action; Mode = $mode }
    if ($rest.Count) { $options.Config = $rest[0] }
    & (Join-Path $PSScriptRoot 'environnement/scripts/site.ps1') @options
    exit $LASTEXITCODE
}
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
    $config = $null
    if ($artisanArgs.Count -gt 0 -and $artisanArgs[0] -eq '--env-file') {
        if ($artisanArgs.Count -lt 2) { Write-Error 'Usage : jdgenest artisan --env-file FICHIER [arguments Artisan]'; exit 64 }
        $config = (Resolve-Path -LiteralPath $artisanArgs[1] -ErrorAction Stop).Path
        $artisanArgs = @($artisanArgs | Select-Object -Skip 2)
    }
    & (Join-Path $PSScriptRoot 'environnement/scripts/artisan.ps1') -Config $config -ArtisanArguments $artisanArgs
    exit $LASTEXITCODE
}
if ($Arguments[0] -eq 'init') {
    $options = @($Arguments | Select-Object -Skip 1)
    if ($options.Count -gt 0 -and $options[0] -in '--help','-h') {
        Get-Content -Encoding UTF8 (Join-Path $PSScriptRoot 'environnement/docs/init.txt')
        exit 0
    }
    $bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    if (-not (Test-Path -LiteralPath $bash)) { throw 'Git Bash requis pour cet assistant.' }
    $script = (Join-Path $PSScriptRoot 'environnement/scripts/init.sh').Replace('\','/')
    $options = @($options | ForEach-Object { $_.Replace('\','/') })
    & $bash $script --windows @options
    exit $LASTEXITCODE
}
& (Join-Path $PSScriptRoot 'environnement/scripts/site.ps1') @Arguments
exit $LASTEXITCODE
