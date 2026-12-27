param([string]$Task = 'task')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = Join-Path $temp ('jdgenest-task-test-' + [char]0x00e9 + ' espace-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixture | Out-Null
try {
    Copy-Item (Join-Path $root 'Taskfile.yml') $fixture
    New-Item -ItemType Directory -Force (Join-Path $fixture 'environnement/scripts') | Out-Null
    @'
#!/usr/bin/env bash
printf '%s\0' "$@" > "$JDG_TASK_ARTISAN_CAPTURE"
if [[ -n ${JDG_TASK_CONFIG_CAPTURE:-} ]]; then printf '%s' "${JDGENEST_ENV_FILE:-}" > "$JDG_TASK_CONFIG_CAPTURE"; fi
exit 37
'@ | Set-Content -Encoding ASCII (Join-Path $fixture 'environnement/scripts/artisan.sh')
    @'
param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Arguments)
[Console]::Out.Write((ConvertTo-Json -InputObject @($Arguments) -Compress))
exit 37
'@ | Set-Content -Encoding UTF8 (Join-Path $fixture 'environnement/scripts/site.ps1')
    $ErrorActionPreference = 'Continue'
    $accented = 'texte accentu' + [char]0x00e9
    $env:JDG_TASK_ARTISAN_CAPTURE = (Join-Path $fixture 'artisan-arguments.txt').Replace('\','/')
    $output = & $Task --exit-code --dir $fixture artisan -- 'demo:command' '--option=deux mots' $accented 'literal $variable' '$(echo unsafe)' 2>$null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -ne 37) { throw 'Le code de retour en erreur a été perdu.' }
    $pieces = [IO.File]::ReadAllText($env:JDG_TASK_ARTISAN_CAPTURE, [Text.Encoding]::UTF8).Split([char]0)
    $actual = @($pieces[0..($pieces.Count - 2)])
    $expected = @('--windows-dev', 'demo:command', '--option=deux mots', $accented, 'literal $variable', '$(echo unsafe)')
    if ($actual.Count -ne $expected.Count) { throw 'Nombre d’arguments incorrect.' }
    for ($i = 0; $i -lt $expected.Count; $i++) {
        if ($actual[$i] -cne $expected[$i]) { throw "Argument $i incorrect." }
    }
    $previousConfig = [Environment]::GetEnvironmentVariable('JDGENEST_ENV_FILE', 'Process')
    $previousCapture = [Environment]::GetEnvironmentVariable('JDG_TASK_CONFIG_CAPTURE', 'Process')
    try {
        $env:JDGENEST_ENV_FILE = Join-Path $fixture 'configuration session.env'
        $env:JDG_TASK_CONFIG_CAPTURE = (Join-Path $fixture 'selection.txt').Replace('\','/')
        $explicitArtisan = Join-Path $fixture 'configuration explicite.env'
        $ErrorActionPreference = 'Continue'
        $null = & $Task --exit-code --dir $fixture artisan -- --env-file $explicitArtisan --version 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        $pieces = [IO.File]::ReadAllText($env:JDG_TASK_ARTISAN_CAPTURE, [Text.Encoding]::UTF8).Split([char]0)
        if ($code -ne 37 -or $pieces[1] -cne '--env-file' -or $pieces[2].Replace('\','/') -cne $explicitArtisan.Replace('\','/')) { throw 'Transmission Artisan explicite incorrecte.' }
        $ErrorActionPreference = 'Continue'
        $null = & $Task --exit-code --dir $fixture artisan -- --version 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -ne 37 -or [IO.File]::ReadAllText($env:JDG_TASK_CONFIG_CAPTURE) -cne $env:JDGENEST_ENV_FILE.Replace('\','/')) { throw 'Configuration Artisan de session ignoree.' }
    } finally {
        $ErrorActionPreference = 'Stop'
        [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $previousConfig, 'Process')
        [Environment]::SetEnvironmentVariable('JDG_TASK_CONFIG_CAPTURE', $previousCapture, 'Process')
    }
    Remove-Item Env:JDG_TASK_ARTISAN_CAPTURE
    $settings = Join-Path $fixture ('config ' + [char]0x00e9 + '.env')
    $destination = Join-Path $fixture ('backup ' + [char]0x00e9)
    $capture = Join-Path $fixture 'backup-arguments.txt'
    @'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$JDG_TASK_ARCHIVE_CAPTURE"
exit 37
'@ | Set-Content -Encoding ASCII (Join-Path $fixture 'environnement/scripts/backup.sh')
    $previousArchiveCapture = [Environment]::GetEnvironmentVariable('JDG_TASK_ARCHIVE_CAPTURE', 'Process')
    $env:JDG_TASK_ARCHIVE_CAPTURE = $capture.Replace('\','/')
    $ErrorActionPreference = 'Continue'
    $output = & $Task --exit-code --dir $fixture backup -- --env-file $settings --all $destination 2>$null
    $ErrorActionPreference = 'Stop'
    [Environment]::SetEnvironmentVariable('JDG_TASK_ARCHIVE_CAPTURE', $previousArchiveCapture, 'Process')
    if ($LASTEXITCODE -ne 37) { throw 'Le code de retour de backup a été perdu.' }
    $actual = [IO.File]::ReadAllLines($capture, [Text.Encoding]::UTF8)
    $expected = @('--task', '--windows-dev', '--env-file', $settings.Replace('\','/'), '--all', $destination.Replace('\','/'))
    if ($actual.Count -ne $expected.Count) { throw 'Nombre d’arguments backup incorrect.' }
    for ($i = 0; $i -lt $expected.Count; $i++) {
        if ($actual[$i] -cne $expected[$i]) { throw "Argument backup $i incorrect." }
    }
    Copy-Item (Join-Path $fixture 'environnement/scripts/backup.sh') (Join-Path $fixture 'environnement/scripts/permissions.sh')
    Copy-Item (Join-Path $fixture 'environnement/scripts/backup.sh') (Join-Path $fixture 'environnement/scripts/migrate-legacy.sh')
    $env:JDG_TASK_ARCHIVE_CAPTURE = $capture.Replace('\','/')
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture permissions -- fix --env-file $settings 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $actual = [IO.File]::ReadAllLines($capture, [Text.Encoding]::UTF8)
    $expected = @('--task', '--windows-dev', 'fix', '--env-file', $settings.Replace('\','/'))
    if ($code -ne 37 -or (Compare-Object $actual $expected -SyncWindow 0)) { throw 'Arguments permissions incorrects.' }
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture migrate-legacy -- --env-file $settings 'file.sql' 'images' 'storage' $destination 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    [Environment]::SetEnvironmentVariable('JDG_TASK_ARCHIVE_CAPTURE', $previousArchiveCapture, 'Process')
    $actual = [IO.File]::ReadAllLines($capture, [Text.Encoding]::UTF8)
    $expected = @('--task', '--windows-dev', '--env-file', $settings.Replace('\','/'), 'file.sql', 'images', 'storage', $destination.Replace('\','/'))
    if ($code -ne 37 -or (Compare-Object $actual $expected -SyncWindow 0)) { throw 'Arguments de migration incorrects.' }
    $previousConfig = [Environment]::GetEnvironmentVariable('JDGENEST_ENV_FILE', 'Process')
    try {
        $env:JDGENEST_ENV_FILE = Join-Path $fixture 'site-session.env'
        $env:JDG_TASK_SITE_CAPTURE = (Join-Path $fixture 'site-arguments.txt').Replace('\','/')
        @'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$JDG_TASK_SITE_CAPTURE"
printf '%s' "${JDGENEST_ENV_FILE:-}" > "$JDG_TASK_SITE_CAPTURE.env"
exit 37
'@ | Set-Content -Encoding ASCII (Join-Path $fixture 'environnement/scripts/site.sh')
        $ErrorActionPreference = 'Continue'
        $null = & $Task --exit-code --dir $fixture node -- version 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        $actual = [IO.File]::ReadAllLines($env:JDG_TASK_SITE_CAPTURE, [Text.Encoding]::UTF8)
        if ($code -ne 37 -or (Compare-Object $actual @('--windows-dev','node','version') -SyncWindow 0) -or [IO.File]::ReadAllText("$($env:JDG_TASK_SITE_CAPTURE).env") -cne $env:JDGENEST_ENV_FILE.Replace('\','/')) { throw 'Configuration de session outil ignoree.' }
    } finally {
        $ErrorActionPreference = 'Stop'
        [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $previousConfig, 'Process')
        Remove-Item Env:JDG_TASK_SITE_CAPTURE -ErrorAction SilentlyContinue
    }
    @'
param([string]$Action, [string]$Mode, [string]$Config)
[Console]::Out.Write((ConvertTo-Json -InputObject @{ Action = $Action; Mode = $Mode; Config = $Config } -Compress))
exit 37
'@ | Set-Content -Encoding UTF8 (Join-Path $fixture 'environnement/scripts/site.ps1')
    $previousConfig = [Environment]::GetEnvironmentVariable('JDGENEST_ENV_FILE', 'Process')
    try {
        $env:JDGENEST_ENV_FILE = Join-Path $fixture 'release-session.env'
        $releaseExplicit = Join-Path $fixture 'release-explicite.env'
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture update -- --check 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        $actual = ConvertFrom-Json ($output -join "`n")
        if ($code -ne 37 -or $actual.Action -cne 'update' -or $actual.Mode -cne 'check' -or $actual.Config -cne $env:JDGENEST_ENV_FILE) { throw 'Selection update incorrecte.' }
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture rollback -- --confirm-compatible $releaseExplicit 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        $actual = ConvertFrom-Json ($output -join "`n")
        if ($code -ne 37 -or $actual.Action -cne 'rollback' -or $actual.Mode -cne 'confirm-compatible' -or $actual.Config -cne $releaseExplicit) { throw 'Selection rollback incorrecte.' }
        $ErrorActionPreference = 'Continue'
        $null = & $Task --exit-code --dir $fixture update -- --check first second 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -ne 64) { throw 'Arguments update invalides acceptes.' }
    } finally {
        $ErrorActionPreference = 'Stop'
        [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $previousConfig, 'Process')
    }
    Copy-Item -Force (Join-Path $root 'environnement/scripts/site.ps1') (Join-Path $fixture 'environnement/scripts/site.ps1')
    Copy-Item -Force (Join-Path $root 'environnement/scripts/compose-context.ps1') (Join-Path $fixture 'environnement/scripts/compose-context.ps1')
    foreach ($name in 'site.sh','compose-context.sh','secret-mode.sh') { Copy-Item -Force (Join-Path $root "environnement/scripts/$name") (Join-Path $fixture "environnement/scripts/$name") }
    [IO.File]::WriteAllText((Join-Path $fixture 'environnement/prod.yml'), "services: {}`n")
    $production = Join-Path $fixture 'production synthétique.env'
    Set-Content -LiteralPath $production -Value 'SITE_ENV=production' -Encoding ASCII
    foreach ($tool in @('node', 'composer')) {
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture $tool -- version $production 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -eq 0 -or ($output -join "`n") -notmatch 'Commande r.serv.e au d.veloppement') { throw "$tool accepte une configuration de production." }
    }
    Copy-Item -Force (Join-Path $root 'environnement/scripts/permissions.sh') (Join-Path $fixture 'environnement/scripts/permissions.sh')
    Copy-Item -Force (Join-Path $root 'environnement/scripts/migrate-legacy.sh') (Join-Path $fixture 'environnement/scripts/migrate-legacy.sh')
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture permissions -- fix --env-file (Join-Path $fixture 'absent.env') 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -ne 64) { throw 'Configuration absente acceptee pour permissions.' }
    $migrationOutput = Join-Path $fixture 'migration-output'
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture migrate-legacy -- --env-file $production (Join-Path $fixture 'absent.sql') $fixture $fixture $migrationOutput 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -eq 0 -or (Test-Path -LiteralPath $migrationOutput)) { throw 'Source de migration absente acceptee.' }

    New-Item -ItemType Directory -Force (Join-Path $fixture 'environnement/scripts'), (Join-Path $fixture 'environnement/docs') | Out-Null
    Copy-Item (Join-Path $root 'environnement/scripts/init.sh') (Join-Path $fixture 'environnement/scripts/init.sh')
    Copy-Item (Join-Path $root 'environnement/docs/init.txt') (Join-Path $fixture 'environnement/docs/init.txt')
    $previousConfig = [Environment]::GetEnvironmentVariable('JDGENEST_ENV_FILE', 'Process')
    $previousBash = [Environment]::GetEnvironmentVariable('JDGENEST_BASH', 'Process')
    try {
        $env:JDGENEST_ENV_FILE = Join-Path $fixture 'configuration-absente'
        $env:JDGENEST_BASH = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
        $ErrorActionPreference = 'Continue'
        $null = & $Task --exit-code --dir $fixture init -- --help 2>$null
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -ne 0) { throw 'Git Bash explicite ne fonctionne pas.' }
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture init 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -eq 0 -or ($output -join "`n") -notmatch 'Configuration introuvable') { throw 'Configuration de session sans arguments non verifiee.' }
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture init -- --check 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -eq 0 -or ($output -join "`n") -notmatch 'Configuration introuvable') { throw 'Configuration de session absente acceptee.' }
        $explicit = Join-Path $fixture 'configuration explicite.env'
        Set-Content -LiteralPath $explicit -Value 'SITE_ENV=synthetic-invalid' -Encoding ASCII
        $ErrorActionPreference = 'Continue'
        $output = & $Task --exit-code --dir $fixture init -- --check $explicit 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -eq 0 -or ($output -join "`n") -notmatch 'SITE_ENV invalide') { throw 'Priorite de la configuration explicite incorrecte.' }
    } finally {
        $ErrorActionPreference = 'Stop'
        [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $previousConfig, 'Process')
        [Environment]::SetEnvironmentVariable('JDGENEST_BASH', $previousBash, 'Process')
    }
    'Tests Task synthétiques : OK.'
} finally {
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $resolved) -notlike 'jdgenest-task-test-*') { throw 'Nettoyage de fixture refusé.' }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
