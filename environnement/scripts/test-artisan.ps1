param([switch]$InteractiveProbe)
$ErrorActionPreference = 'Stop'

# This test copies the launchers and intercepts Docker. It never reaches Docker
# or the project's configuration, containers, secrets or data.
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = Join-Path $tempRoot ('jdg-artisan-ps-' + [guid]::NewGuid().ToString('N'))
$resolvedFixture = [IO.Path]::GetFullPath($fixture)
if (-not $resolvedFixture.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Fixture invalide.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
function Write-TestFile([string]$Path, [string]$Value) {
    [IO.File]::WriteAllText($Path, $Value, $utf8)
}

try {
    New-Item -ItemType Directory -Path (Join-Path $fixture 'environnement/scripts'), (Join-Path $fixture 'environnement/config'), (Join-Path $fixture 'environnement/docs') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'jdgenest.ps1') -Destination (Join-Path $fixture 'jdgenest.ps1')
    foreach ($name in 'artisan.ps1','secret-mode.ps1','compose-context.ps1','site.ps1') {
        Copy-Item -LiteralPath (Join-Path $root "environnement/scripts/$name") -Destination (Join-Path $fixture "environnement/scripts/$name")
    }
    foreach ($name in 'aide.txt','aide-dev.txt') { Copy-Item -LiteralPath (Join-Path $root "environnement/docs/$name") -Destination (Join-Path $fixture "environnement/docs/$name") }
    foreach ($name in 'docker-compose.yml','environnement/dev.yml','environnement/prod.yml','environnement/secrets-env.yml','environnement/secrets-file.yml','environnement/config/dev.defaults','environnement/config/mail-secret-env.yml','environnement/config/mail-secret-file.yml') {
        Write-TestFile (Join-Path $fixture $name) "# synthetic`n"
    }
    Write-TestFile (Join-Path $fixture '.env') "SITE_ENV=local`nSECRET_MODE=env`nRELEASE=dev`n"
    $explicitDev = Join-Path $fixture 'dev configuration.defaults'
    $explicitProd = Join-Path $fixture 'production configuration.defaults'
    Write-TestFile $explicitDev "SITE_ENV=local`nSECRET_MODE=env`nRELEASE=dev`n"
    Write-TestFile $explicitProd "SITE_ENV=production`nSECRET_MODE=file`nRELEASE=prod`nSECRET_DIR=/synthetic-only`n"

    $runner = @'
$ErrorActionPreference = 'Stop'
function global:docker {
    $hash = 'a' * 64
    if ($args[0] -eq 'inspect') {
        if ($env:JDG_TEST_BAD_HASH -eq '1') { $hash = '0' * 64 }
        $global:LASTEXITCODE = 0
        Write-Output ('{"com.docker.compose.config-hash":"' + $hash + '"}')
        return
    }
    if ($args -contains 'config' -and $args -contains '--hash') { $global:LASTEXITCODE = 0; Write-Output "site $hash"; return }
    if ($args -contains 'ps' -and $args -contains '-q') { $global:LASTEXITCODE = 0; Write-Output ('1' * 64); return }
    [IO.File]::WriteAllText($env:JDG_TEST_CAPTURE, (ConvertTo-Json -InputObject @($args) -Depth 10 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    [Console]::Out.WriteLine('SYNTHETIC-STDOUT')
    [Console]::Error.WriteLine('SYNTHETIC-STDERR')
    $global:LASTEXITCODE = [int]$env:JDG_TEST_EXIT
}
$arguments = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($env:JDG_TEST_INPUT, [Text.Encoding]::UTF8))
& (Join-Path $PSScriptRoot 'jdgenest.ps1') @arguments
exit $LASTEXITCODE
'@
    $runnerPath = Join-Path $fixture 'runner.ps1'
    Write-TestFile $runnerPath $runner
    $powershell = (Get-Command powershell.exe -CommandType Application -ErrorAction Stop).Source

    function Invoke-Scenario([object[]]$Arguments, [string]$MailSecret, [int]$DockerExit, [string]$BadHash = '0') {
        $inputPath = Join-Path $fixture 'arguments.json'
        $capturePath = Join-Path $fixture 'docker-arguments.json'
        if (Test-Path -LiteralPath $capturePath) { Remove-Item -LiteralPath $capturePath }
        Write-TestFile $inputPath (ConvertTo-Json -InputObject @($Arguments) -Depth 10 -Compress)
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $powershell
        $psi.Arguments = '-NoProfile -NonInteractive -File "' + $runnerPath + '"'
        $psi.WorkingDirectory = $fixture
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.EnvironmentVariables['JDG_TEST_INPUT'] = $inputPath
        $psi.EnvironmentVariables['JDG_TEST_CAPTURE'] = $capturePath
        $psi.EnvironmentVariables['JDG_TEST_EXIT'] = [string]$DockerExit
        $psi.EnvironmentVariables['JDG_TEST_BAD_HASH'] = $BadHash
        $psi.EnvironmentVariables['JDGENEST_MAIL_SECRET'] = $MailSecret
        foreach ($key in 'SITE_ENV','APP_ENV','JDGENEST_ENV','JDGENEST_ENV_FILE') { $psi.EnvironmentVariables.Remove($key) }
        $process = [Diagnostics.Process]::Start($psi)
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEnd()
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        $captured = if (Test-Path -LiteralPath $capturePath) { ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($capturePath, [Text.Encoding]::UTF8)) } else { @() }
        return @{ Exit = $process.ExitCode; Stdout = $stdout; Stderr = $stderr; Docker = $captured }
    }

    function Assert-Invocation($Result, [object[]]$Expected, [string]$ProfileFile, [string]$SecretFile) {
        Assert-True ($Result.Docker.Count -gt 0) 'Docker simule non appele.'
        Assert-True ($Result.Docker -contains 'exec') 'Commande exec absente.'
        Assert-True ($Result.Docker -contains '-T') 'TTY non desactive pour flux rediriges.'
        Assert-True ($Result.Docker -contains '--user' -and $Result.Docker -contains 'www-data') 'Utilisateur applicatif absent.'
        Assert-True ($Result.Docker -contains 'site' -and $Result.Docker -contains '/usr/local/bin/site-start') 'Mecanisme de secrets absent.'
        Assert-True (($Result.Docker | Where-Object { $_ -replace '\\','/' -match "/$ProfileFile$" }).Count -ge 1) "Profil $ProfileFile absent."
        Assert-True (($Result.Docker | Where-Object { $_ -replace '\\','/' -match "/$SecretFile$" }).Count -ge 1) "Secrets $SecretFile absents."
        $encoded = [string]$Result.Docker[-1]
        $decoded = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded))
        $actual = ConvertFrom-Json -InputObject $decoded
        Assert-True ($actual.Count -eq $Expected.Count) 'Nombre d arguments Artisan modifie.'
        for ($i = 0; $i -lt $Expected.Count; $i++) {
            Assert-True ([string]$actual[$i] -ceq [string]$Expected[$i]) "Argument Artisan $i modifie."
        }
        Assert-True ($Result.Stdout -match 'SYNTHETIC-STDOUT') 'Sortie standard perdue.'
        Assert-True ($Result.Stderr -match 'SYNTHETIC-STDERR') 'Sortie erreur perdue.'
    }

    $artisanArgs = @('demo:command', '', '--option=deux mots', 'guillemet "interne"', 'litteral $variable', '--', '-x')
    $local = Invoke-Scenario (@('artisan') + $artisanArgs) '0' 29
    Assert-True ($local.Exit -eq 29) "Code de sortie Docker non transmis : $($local.Exit). $($local.Stderr)"
    Assert-Invocation $local $artisanArgs 'dev\.yml' 'secrets-env\.yml'
    Assert-True ($local.Docker -contains '-p' -and $local.Docker -contains 'jdgenest-dev') 'Projet local incorrect.'

    $noArgs = Invoke-Scenario @('artisan') '0' 0
    Assert-Invocation $noArgs @() 'dev\.yml' 'secrets-env\.yml'

    $dev = Invoke-Scenario (@('artisan', '--env-file', $explicitDev) + $artisanArgs) '1' 0
    Assert-True ($dev.Exit -eq 0) 'Succes non transmis.'
    Assert-Invocation $dev $artisanArgs 'dev\.yml' 'secrets-env\.yml'
    Assert-True ($dev.Docker -contains $explicitDev) 'Configuration explicite DEV absente.'
    Assert-True (($dev.Docker | Where-Object { $_ -replace '\\','/' -match '/mail-secret-env\.yml$' }).Count -ge 1) 'Secret SMTP DEV absent.'

    $prod = Invoke-Scenario (@('artisan', '--env-file', $explicitProd) + $artisanArgs) '1' 0
    Assert-Invocation $prod $artisanArgs 'prod\.yml' 'secrets-file\.yml'
    Assert-True ($prod.Docker -contains $explicitProd) 'Configuration explicite PROD absente.'
    Assert-True (($prod.Docker | Where-Object { $_ -replace '\\','/' -match '/mail-secret-file\.yml$' }).Count -ge 1) 'Secret SMTP PROD absent.'

    $invalid = Invoke-Scenario @('artisan', '--env-file') '0' 0
    Assert-True ($invalid.Exit -ne 0 -and $invalid.Docker.Count -eq 0) 'Configuration absente incorrectement acceptee.'
    $stale = Invoke-Scenario (@('artisan', '--env-file', $explicitDev) + $artisanArgs) '0' 0 '1'
    Assert-True ($stale.Exit -ne 0 -and $stale.Docker.Count -eq 0) 'Configuration divergente acceptee.'
    $devHelp = Invoke-Scenario @('help', $explicitDev) '0' 0
    Assert-True ($devHelp.Exit -eq 0 -and $devHelp.Stdout -match 'images publi' -and $devHelp.Stdout -match 'GitHub') 'Aide DEV incomplete.'
    $prodHelp = Invoke-Scenario @('help', $explicitProd) '0' 0
    Assert-True ($prodHelp.Exit -eq 0 -and $prodHelp.Stdout -notmatch 'DÉVELOPPEMENT AVEC IMAGES PUBLIÉES') 'Aide DEV affichee en production.'
    $debug = Invoke-Scenario @('node', 'debug', $explicitDev) '0' 0
    Assert-True ($debug.Exit -ne 0 -and $debug.Docker.Count -eq 0) 'Node debug doit etre refuse sans appel Docker.'
    $composer = Invoke-Scenario @('composer', 'version', $explicitDev) '0' 0
    Assert-True ($composer.Exit -ne 0 -and $composer.Docker.Count -eq 0) 'Composer doit etre refuse sans appel Docker.'
    $build = Invoke-Scenario @('build', $explicitDev) '0' 0
    Assert-True ($build.Exit -ne 0 -and $build.Docker.Count -eq 0) 'Build local accepte.'
    $prodNode = Invoke-Scenario @('node', 'version', $explicitProd) '0' 0
    Assert-True ($prodNode.Exit -ne 0 -and $prodNode.Docker.Count -eq 0) 'Node accepte en production.'
    if ($InteractiveProbe) {
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw 'Un terminal interactif est requis pour ce test.' }
        $env:JDG_TEST_INPUT = Join-Path $fixture 'interactive-arguments.json'
        $env:JDG_TEST_CAPTURE = Join-Path $fixture 'interactive-docker.json'
        $env:JDG_TEST_EXIT = '0'
        $env:JDG_TEST_BAD_HASH = '0'
        $env:JDGENEST_MAIL_SECRET = '0'
        Write-TestFile $env:JDG_TEST_INPUT (ConvertTo-Json -InputObject @('artisan','list') -Compress)
        & $powershell -NoProfile -NonInteractive -File $runnerPath
        Assert-True ($LASTEXITCODE -eq 0) 'Commande interactive echouee.'
        $interactiveArgs = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($env:JDG_TEST_CAPTURE, [Text.Encoding]::UTF8))
        Assert-True ($interactiveArgs -notcontains '-T') 'TTY interactif desactive.'
        Write-Output 'TTY PowerShell interactif verifie.'
    }
    Write-Output 'Tests Artisan PowerShell synthetiques : OK.'
} finally {
    if (Test-Path -LiteralPath $resolvedFixture) {
        $actual = (Resolve-Path -LiteralPath $resolvedFixture).Path
        if (-not $actual.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $actual) -notlike 'jdg-artisan-ps-*') { throw 'Nettoyage de fixture refuse.' }
        Remove-Item -LiteralPath $actual -Recurse -Force
    }
}
