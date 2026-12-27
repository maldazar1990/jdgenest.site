param([string]$Task = 'task')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = Join-Path $temp ('jdgenest-compose-test-' + [guid]::NewGuid().ToString('N'))
$saved = @{}
foreach ($key in 'JDGENEST_DEV_VENDOR','JDGENEST_MAIL_SECRET','JDGENEST_ENV_FILE','JDGENEST_BASH','JDG_COMPOSE_CAPTURE','PATH','ACTION','OPERATION','EXTRA','COMPOSE_PROFILE','TARGET') { $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
function Assert-Args([string[]]$Actual, [string[]]$Expected) {
    if ($Actual.Count -ne $Expected.Count) { throw 'Nombre d arguments Compose incorrect.' }
    for ($i = 0; $i -lt $Expected.Count; $i++) { if ($Actual[$i] -cne $Expected[$i]) { throw "Argument Compose $i incorrect." } }
}
try {
    New-Item -ItemType Directory -Force (Join-Path $fixture 'environnement/scripts') | Out-Null
    Copy-Item (Join-Path $root 'environnement/scripts/secret-mode.ps1') (Join-Path $fixture 'environnement/scripts/secret-mode.ps1')
    . (Join-Path $root 'environnement/scripts/compose-context.ps1')
    [IO.File]::WriteAllText((Join-Path $fixture '.env'), "SITE_ENV=local`nSECRET_MODE=env`n")
    $env:JDGENEST_DEV_VENDOR = '1'
    $env:JDGENEST_MAIL_SECRET = '1'
    $selection = Get-SiteProfile -Root $fixture -Action 'status'
    if (-not $selection.IsLocal -or $selection.Profile -ne 'dev') { throw 'Profil local incorrect.' }
    $actual = @(Get-SiteComposeArgs -Root $fixture -IsLocal $selection.IsLocal -ResolvedConfig $selection.ResolvedConfig -Profile $selection.Profile)
    $expected = @('compose','--project-directory','.','--env-file','environnement/config/dev.defaults','--env-file','.env',
        '-p','jdgenest-dev','-f','docker-compose.yml','-f','environnement/dev.yml','-f','environnement/async.yml',
        '-f','environnement/async-dev.yml','-f','environnement/dev-vendor.yml','-f','environnement/secrets-env.yml',
        '-f','environnement/config/mail-secret-env.yml','-f','environnement/config/mail-secret-async.yml')
    Assert-Args $actual $expected
    $production = Join-Path $fixture 'production configuration.env'
    [IO.File]::WriteAllText($production, "SITE_ENV=production`nSECRET_MODE=file`n")
    $env:JDGENEST_DEV_VENDOR = '0'
    $selection = Get-SiteProfile -Config $production -Root $fixture -Action 'status'
    if ($selection.IsLocal -or $selection.Profile -ne 'prod') { throw 'Profil de production incorrect.' }
    $actual = @(Get-SiteComposeArgs -Root $fixture -IsLocal $selection.IsLocal -ResolvedConfig $selection.ResolvedConfig -Profile $selection.Profile)
    $expected = @('compose','--project-directory','.','--env-file',$production,'-f','docker-compose.yml',
        '-f','environnement/prod.yml','-f','environnement/async.yml','-f','environnement/secrets-file.yml',
        '-f','environnement/config/mail-secret-file.yml','-f','environnement/config/mail-secret-async.yml')
    Assert-Args $actual $expected

    # Comparer Task et site.ps1 avec un executable Docker synthetique.
    Copy-Item (Join-Path $root 'Taskfile.yml') $fixture
    Copy-Item (Join-Path $root 'environnement/scripts/site.ps1') (Join-Path $fixture 'environnement/scripts/site.ps1')
    Copy-Item (Join-Path $root 'environnement/scripts/compose-context.ps1') (Join-Path $fixture 'environnement/scripts/compose-context.ps1')
    Copy-Item (Join-Path $root 'environnement/scripts/compose-context.sh') (Join-Path $fixture 'environnement/scripts/compose-context.sh')
    Copy-Item (Join-Path $root 'environnement/scripts/secret-mode.sh') (Join-Path $fixture 'environnement/scripts/secret-mode.sh')
    New-Item -ItemType Directory -Force (Join-Path $fixture 'environnement/config') | Out-Null
    [IO.File]::WriteAllText((Join-Path $fixture 'environnement/config/dev.defaults'), "SITE_ENV=local`n")
    foreach ($name in 'dev.yml','prod.yml') { [IO.File]::WriteAllText((Join-Path $fixture "environnement/$name"), "services: {}`n") }
    $bin = Join-Path $fixture 'bin'
    New-Item -ItemType Directory -Force $bin | Out-Null
    [IO.File]::WriteAllText((Join-Path $bin 'docker.cmd'), "@echo off`r`n`"%ProgramFiles%\Git\bin\bash.exe`" `"%~dp0docker`" %*`r`nexit /b %errorlevel%`r`n", [Text.Encoding]::ASCII)
    $dockerMock = @'
#!/usr/bin/env bash
capture=$(cygpath -u "$JDG_COMPOSE_CAPTURE")
printf '%s\0' "$@" > "$capture"
exit 37
'@
    [IO.File]::WriteAllText((Join-Path $bin 'docker'), $dockerMock.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding($false)))
    $env:PATH = "$bin;$($saved.PATH)"
    $env:JDGENEST_BASH = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
    $dockerForPowerShell = (Get-Command docker -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $bashDockerPath = (& $env:JDGENEST_BASH -c 'command -v docker').Trim()
    $dockerForBash = & (Join-Path $env:ProgramFiles 'Git/usr/bin/cygpath.exe') -w $bashDockerPath
    if ($LASTEXITCODE -ne 0 -or $dockerForPowerShell -ine (Join-Path $bin 'docker.cmd') -or "$dockerForBash".Trim() -ine (Join-Path $bin 'docker')) {
        throw 'Docker simule non prioritaire : test refuse.'
    }
    $env:ACTION = 'install'; $env:OPERATION = 'up'; $env:EXTRA = '--force-recreate'; $env:COMPOSE_PROFILE = 'worker'; $env:TARGET = 'worker'
    $session = Join-Path $fixture 'session configuration.env'
    [IO.File]::WriteAllText($session, "SITE_ENV=local`nSECRET_MODE=file`n")
    $cases = @(
        @{ Explicit = $null; Session = $null; Vendor = '1' },
        @{ Explicit = $null; Session = $session; Vendor = '0' },
        @{ Explicit = $production; Session = $session; Vendor = '0' },
        @{ Explicit = $null; Session = $null; Vendor = '0'; Missing = $true }
    )
    foreach ($case in $cases) {
        if ($case.Missing) { Move-Item -LiteralPath (Join-Path $fixture '.env') -Destination (Join-Path $fixture '.env.hidden') }
        [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $case.Session, 'Process')
        $env:JDGENEST_DEV_VENDOR = $case.Vendor
        foreach ($action in 'config','status','logs','stop','stop-worker','stop-scheduler') {
            $env:JDG_COMPOSE_CAPTURE = Join-Path $fixture 'compose-before.txt'
            $siteArgs = @('-NoProfile','-File',(Join-Path $fixture 'environnement/scripts/site.ps1'),$action)
            if ($case.Explicit) { $siteArgs += $case.Explicit }
            elseif ($case.Session) { $siteArgs += $case.Session }
            $ErrorActionPreference = 'Continue'
            $null = & powershell.exe @siteArgs 2>$null
            $oldCode = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
            $before = [IO.File]::ReadAllText($env:JDG_COMPOSE_CAPTURE)
            $env:JDG_COMPOSE_CAPTURE = Join-Path $fixture 'compose-after.txt'
            $taskArgs = @('--exit-code','--dir',$fixture,$action)
            if ($case.Explicit) { $taskArgs += @('--',$case.Explicit) }
            $ErrorActionPreference = 'Continue'
            $null = & $Task @taskArgs 2>$null
            $newCode = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
            $after = [IO.File]::ReadAllText($env:JDG_COMPOSE_CAPTURE)
            if ($oldCode -ne 37 -or $newCode -ne 37 -or $before -cne $after) { throw "Commande Compose differente : $action." }
        }
        if ($case.Missing) { Move-Item -LiteralPath (Join-Path $fixture '.env.hidden') -Destination (Join-Path $fixture '.env') }
    }
    $env:JDG_COMPOSE_CAPTURE = Join-Path $fixture 'variable-override.txt'
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture status 'OPERATION=up' 'EXTRA=--force-recreate' -- $production 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $captured = @([IO.File]::ReadAllText($env:JDG_COMPOSE_CAPTURE) -split [char]0 | Where-Object { $_ })
    if ($code -ne 37 -or $captured -notcontains 'ps' -or $captured -contains 'up' -or $captured -contains '--force-recreate') { throw 'Operation Compose modifiee par des variables Task.' }
    [Environment]::SetEnvironmentVariable('JDGENEST_ENV_FILE', $null, 'Process')
    $env:JDGENEST_DEV_VENDOR = '1'
    $rejected = $false
    try { $null = @(Get-SiteComposeArgs -Root $fixture -IsLocal $selection.IsLocal -ResolvedConfig $selection.ResolvedConfig -Profile $selection.Profile) } catch { $rejected = $true }
    if (-not $rejected) { throw 'Vendor DEV accepte en production.' }
    $env:JDG_COMPOSE_CAPTURE = Join-Path $fixture 'forbidden-compose.txt'
    if (Test-Path -LiteralPath $env:JDG_COMPOSE_CAPTURE) { Remove-Item -LiteralPath $env:JDG_COMPOSE_CAPTURE }
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture status -- $production 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -eq 0 -or (Test-Path -LiteralPath $env:JDG_COMPOSE_CAPTURE)) { throw 'Task a accepte vendor DEV en production.' }
    [IO.File]::WriteAllText($production, "SITE_ENV=production`nAPP_ENV=local`n")
    $rejected = $false
    try { $null = Get-SiteProfile -Config $production -Root $fixture -Action 'status' } catch { $rejected = $true }
    if (-not $rejected) { throw 'Profils contradictoires acceptes.' }
    $env:JDGENEST_DEV_VENDOR = '0'
    $ErrorActionPreference = 'Continue'
    $null = & $Task --exit-code --dir $fixture status -- $production 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -eq 0 -or (Test-Path -LiteralPath $env:JDG_COMPOSE_CAPTURE)) { throw 'Task a accepte des profils contradictoires.' }
    'Contexte Compose PowerShell synthetique : OK.'
} finally {
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $resolved) -notlike 'jdgenest-compose-test-*') { throw 'Nettoyage de fixture refuse.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
