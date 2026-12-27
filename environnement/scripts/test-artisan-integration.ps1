param([string]$Image = 'jdgenest-site:dev', [string]$Task = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = [IO.Path]::GetFullPath((Join-Path $tempRoot ('jdg-artisan-integration-' + [guid]::NewGuid().ToString('N'))))
if (-not $fixture.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Fixture invalide.' }
$project = 'jdg-artisan-test-' + [guid]::NewGuid().ToString('N').Substring(0,12)
$utf8 = New-Object Text.UTF8Encoding($false)
$started = $false
try {
    docker image inspect $Image *> $null
    if ($LASTEXITCODE) { throw "Image de test absente : $Image" }
    New-Item -ItemType Directory -Force -Path (Join-Path $fixture 'environnement/scripts'), (Join-Path $fixture 'environnement/config'), (Join-Path $fixture 'secrets') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'jdgenest.ps1') -Destination $fixture
    foreach ($name in 'artisan.ps1','secret-mode.ps1','artisan.sh','secret-mode.sh') { Copy-Item -LiteralPath (Join-Path $root "environnement/scripts/$name") -Destination (Join-Path $fixture "environnement/scripts/$name") }
    foreach ($name in 'app_key','db_password','redis_password') { [IO.File]::WriteAllText((Join-Path $fixture "secrets/$name"), 'synthetic-only', $utf8) }
    $fakeArtisan = Join-Path $fixture 'artisan.php'
    [IO.File]::WriteAllText($fakeArtisan, '<?php fwrite(STDOUT,json_encode(["arguments"=>array_slice($argv,1),"stdin"=>stream_get_contents(STDIN)],JSON_UNESCAPED_UNICODE)); fwrite(STDERR,"SYNTHETIC-ERROR"); exit(37);', $utf8)
    $artisanPath = $fakeArtisan.Replace('\','/')
    $secretsPath = (Join-Path $fixture 'secrets').Replace('\','/')
    $composeFile = Join-Path $fixture 'docker-compose.yml'
    $yaml = @"
name: $project
services:
  site:
    image: '$Image'
    user: www-data
    entrypoint: [sleep, infinity]
    network_mode: none
    volumes:
      - type: bind
        source: '$artisanPath'
        target: /srv/site/artisan
        read_only: true
      - type: bind
        source: '$secretsPath'
        target: /run/secrets
        read_only: true
"@
    [IO.File]::WriteAllText($composeFile, $yaml, $utf8)
    foreach ($name in 'dev.yml','secrets-env.yml') { [IO.File]::WriteAllText((Join-Path $fixture "environnement/$name"), "services: {}`n", $utf8) }
    $config = Join-Path $fixture 'synthetic.defaults'
    [IO.File]::WriteAllText($config, "SITE_ENV=local`nSECRET_MODE=env`nSTACK_NAME=$project`n", $utf8)
    $composeArgs = @('compose','--project-directory',$fixture,'--env-file',$config,'-p',$project,'-f',$composeFile,'-f',(Join-Path $fixture 'environnement/dev.yml'),'-f',(Join-Path $fixture 'environnement/secrets-env.yml'))
    $started = $true
    $ErrorActionPreference = 'Continue'
    docker @composeArgs up -d --no-build 2>$null | Out-Null
    $upStatus = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($upStatus) { throw 'Démarrage du conteneur synthétique impossible.' }
    $runner = @'
$accent = [string][char]0x00e9
$env:JDGENEST_ENV_FILE = Join-Path $PSScriptRoot 'synthetic.defaults'
& (Join-Path $PSScriptRoot 'jdgenest.ps1') artisan 'demo:command' '' '--option=deux mots' 'guillemet "interne"' "unicode-$accent" '--' '-x'
exit $LASTEXITCODE
'@
    $runnerPath = Join-Path $fixture 'runner.ps1'
    [IO.File]::WriteAllText($runnerPath, $runner, $utf8)
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Command powershell.exe -CommandType Application).Source
    $psi.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $runnerPath + '"'
    $psi.WorkingDirectory = $fixture
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($psi)
    $process.StandardInput.Close()
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    if ($process.ExitCode -ne 37) { throw "Code inattendu : $($process.ExitCode). $stderr" }
    $result = ConvertFrom-Json -InputObject $stdout
    $actual = $result.arguments
    $expected = @('demo:command','','--option=deux mots','guillemet "interne"',('unicode-' + [char]0x00e9),'--','-x')
    if ($actual.Count -ne $expected.Count) { throw 'Nombre d arguments incorrect.' }
    for ($i=0; $i -lt $expected.Count; $i++) { if ([string]$actual[$i] -cne [string]$expected[$i]) { throw "Argument $i incorrect." } }
    if ($stderr -notmatch 'SYNTHETIC-ERROR') { throw 'Sortie erreur absente.' }
    $piped = [Diagnostics.Process]::Start($psi)
    $piped.StandardInput.WriteLine('synthetic input')
    $piped.StandardInput.Close()
    $pipedOut = $piped.StandardOutput.ReadToEnd()
    $pipedErr = $piped.StandardError.ReadToEnd()
    $piped.WaitForExit()
    $pipedResult = ConvertFrom-Json -InputObject $pipedOut
    if ($piped.ExitCode -ne 37 -or $pipedResult.stdin.Trim() -ne 'synthetic input' -or $pipedErr -notmatch 'SYNTHETIC-ERROR') { throw 'Flux standard non conserve.' }
    if ($Task) {
        Copy-Item -LiteralPath (Join-Path $root 'Taskfile.yml') -Destination $fixture
        $taskRunner = @'
$accent = [string][char]0x00e9
$env:JDGENEST_ENV_FILE = Join-Path $PSScriptRoot 'synthetic.defaults'
& $env:JDG_INTEGRATION_TASK --exit-code --dir $PSScriptRoot artisan -- 'demo:command' '--option=deux mots' "unicode-$accent"
exit $LASTEXITCODE
'@
        [IO.File]::WriteAllText($runnerPath, $taskRunner, $utf8)
        $psi.EnvironmentVariables['JDG_INTEGRATION_TASK'] = (Get-Command $Task -CommandType Application -ErrorAction Stop).Source
        $taskProcess = [Diagnostics.Process]::Start($psi)
        $taskProcess.StandardInput.WriteLine('synthetic input')
        $taskProcess.StandardInput.Close()
        $taskOut = $taskProcess.StandardOutput.ReadToEnd()
        $taskErr = $taskProcess.StandardError.ReadToEnd()
        $taskProcess.WaitForExit()
        if ($taskProcess.ExitCode -ne 37) { throw "Code Task inattendu : $($taskProcess.ExitCode). $taskErr" }
        $taskResult = ConvertFrom-Json -InputObject $taskOut
        $taskExpected = @('demo:command', '--option=deux mots', ('unicode-' + [char]0x00e9))
        if ($taskResult.arguments.Count -ne $taskExpected.Count) { throw 'Nombre d arguments Task incorrect.' }
        for ($i=0; $i -lt $taskExpected.Count; $i++) { if ([string]$taskResult.arguments[$i] -cne [string]$taskExpected[$i]) { throw "Argument Task $i incorrect." } }
        if ($taskResult.stdin.Trim() -ne 'synthetic input' -or $taskErr -notmatch 'SYNTHETIC-ERROR') { throw 'Flux Task non conserve.' }
        # Git Bash transmet aussi les arguments vides et les guillemets internes.
        $bashRunner = Join-Path $fixture 'runner-task.sh'
        $bashContent = @'
#!/usr/bin/env bash
export JDGENEST_ENV_FILE="$PWD/synthetic.defaults"
exec "$JDG_INTEGRATION_TASK" --exit-code --dir "$PWD" artisan -- 'demo:command' '' '--option=deux mots' 'guillemet "interne"' unicode-$'\u00e9' '--' '-x'
'@
        [IO.File]::WriteAllText($bashRunner, $bashContent.Replace("`r`n", "`n"), $utf8)
        $bashPsi = New-Object Diagnostics.ProcessStartInfo
        $bashPsi.FileName = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
        $bashPsi.Arguments = '"' + $bashRunner + '"'
        $bashPsi.WorkingDirectory = $fixture
        $bashPsi.UseShellExecute = $false
        $bashPsi.CreateNoWindow = $true
        $bashPsi.RedirectStandardInput = $true
        $bashPsi.RedirectStandardOutput = $true
        $bashPsi.RedirectStandardError = $true
        $bashPsi.EnvironmentVariables['JDG_INTEGRATION_TASK'] = $psi.EnvironmentVariables['JDG_INTEGRATION_TASK'].Replace('\','/')
        $bashProcess = [Diagnostics.Process]::Start($bashPsi)
        $bashProcess.StandardInput.Close()
        $bashOut = $bashProcess.StandardOutput.ReadToEnd()
        $bashErr = $bashProcess.StandardError.ReadToEnd()
        $bashProcess.WaitForExit()
        if ($bashProcess.ExitCode -ne 37) { throw "Code Bash Task inattendu : $($bashProcess.ExitCode). $bashErr" }
        $bashResult = ConvertFrom-Json -InputObject $bashOut
        if ($bashResult.arguments.Count -ne $expected.Count) { throw 'Nombre d arguments Bash Task incorrect.' }
        for ($i=0; $i -lt $expected.Count; $i++) { if ([string]$bashResult.arguments[$i] -cne [string]$expected[$i]) { throw "Argument Bash Task $i incorrect." } }
    }
    # A configuration changed after container creation must not run Artisan.
    [IO.File]::WriteAllText((Join-Path $fixture 'environnement/dev.yml'), "services:`n  site:`n    environment:`n      SYNTHETIC_CHANGED: 'true'`n", $utf8)
    $stale = [Diagnostics.Process]::Start($psi)
    $stale.StandardInput.Close()
    $staleOut = $stale.StandardOutput.ReadToEnd()
    $staleErr = $stale.StandardError.ReadToEnd()
    $stale.WaitForExit()
    if ($stale.ExitCode -eq 0 -or $staleErr -notmatch 'diff' -or $staleErr -match 'SYNTHETIC-ERROR') { throw 'Configuration divergente incorrectement acceptee.' }
    Write-Output 'Artisan : Docker réel, arguments et code de sortie synthétiques validés.'
} finally {
    if ($started) {
        $ErrorActionPreference = 'Continue'
        docker @composeArgs down --remove-orphans 2>$null | Out-Null
        $downStatus = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($downStatus) { Write-Warning "Nettoyage du projet synthétique $project incomplet." }
    }
    if (Test-Path -LiteralPath $fixture) {
        $resolved = (Resolve-Path -LiteralPath $fixture).Path
        if (-not $resolved.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $resolved) -notlike 'jdg-artisan-integration-*') { throw 'Nettoyage refusé.' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
