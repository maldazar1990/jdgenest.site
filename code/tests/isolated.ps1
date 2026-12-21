$ErrorActionPreference = 'Stop'
$originalPath = $env:Path
$env:Path = "$env:LOCALAPPDATA\JDGenestLocal\php86;C:\Program Files\Git\cmd;C:\Program Files\nodejs;$env:APPDATA\npm;$env:Path"
$composer = "$env:LOCALAPPDATA\ComposerSetup\bin\composer.phar"
$stage = Join-Path $env:TEMP ('jdgenest-' + [Guid]::NewGuid().ToString('N'))

function Invoke-CheckedCommand([string]$Program, [string[]]$Arguments) {
    Get-Command $Program -ErrorAction Stop | Out-Null
    # Windows PowerShell wraps native stderr as ErrorRecord when redirected.
    $ErrorActionPreference = 'Continue'
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program a retourne $LASTEXITCODE" }
}

Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    New-Item -ItemType Directory -Path $stage | Out-Null
    Write-Host "Copie de test $stage"
    $sources = git ls-files -co --exclude-standard -- app config database/migrations lang resources routes bootstrap/app.php artisan public/index.php tests/smoke.php vite.config.js package.json pnpm-lock.yaml pnpm-workspace.yaml composer.json composer.lock
    if ($LASTEXITCODE -ne 0) { throw 'Inventaire Git impossible' }
    foreach ($file in $sources) {
        if ($file -notmatch '\.(php|js|scss|css|json|vue|ts)$|^artisan$|^composer.lock$|^pnpm-(lock|workspace).yaml$') { continue }
        if ($file -match '(^|/)(images|dumps|\.env[^/]*)(/|$)') { continue }
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { continue }
        $target = Join-Path $stage $file
        [IO.Directory]::CreateDirectory((Split-Path -Parent $target)) | Out-Null
        Copy-Item -LiteralPath $file -Destination $target
    }
    Set-Location $stage
    foreach ($path in 'bootstrap/cache','storage/app','storage/framework/views','storage/framework/cache/data','storage/framework/sessions','storage/logs') {
        [IO.Directory]::CreateDirectory((Join-Path $stage $path)) | Out-Null
    }
    New-Item -ItemType File .isolated-test | Out-Null
    Invoke-CheckedCommand php @($composer, 'validate', '--no-check-publish')
    Invoke-CheckedCommand php @($composer, 'install', '--no-interaction', '--no-plugins', '--no-scripts', '--prefer-dist')
    Invoke-CheckedCommand php @($composer, 'check-platform-reqs')
    Invoke-CheckedCommand pnpm.cmd @('install', '--frozen-lockfile', '--ignore-scripts')
    Invoke-CheckedCommand pnpm.cmd @('build')
    Invoke-CheckedCommand php @('tests/smoke.php')
} finally {
    Pop-Location
    $env:Path = $originalPath
}
