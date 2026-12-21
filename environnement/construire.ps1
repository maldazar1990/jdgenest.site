param([ValidatePattern('^[a-z0-9][a-z0-9_.-]+$')][string]$Tag = 'dev')
# Stage only build inputs in a regular directory. BuildKit can reject OneDrive reparse points.
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
$context = Join-Path $env:TEMP ('jdg-build-'+[guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path $context | Out-Null
    $files = git -c core.quotePath=false ls-files --cached --others --exclude-standard -- code
    if ($LASTEXITCODE) { throw 'Cannot list project files.' }
    foreach ($name in $files) {
        if ($name -notmatch '^code/(artisan$|composer\.(json|lock)$|package\.json$|pnpm-(workspace|lock)\.yaml$|vite\.config\.js$|app/.*\.php$|bootstrap/app\.php$|config/[^/]+\.php$|routes/[^/]+\.php$|database/migrations/.*\.php$|lang/.*\.(json|php)$|resources/.*\.(php|js|css|scss)$|public/(index\.php|vendor/.*\.(js|css|json)|front/js/app\.js)$)') { continue }
        if ($name -match '/images/|/\.env' -or !(Test-Path -LiteralPath $name -PathType Leaf)) { continue }
        $dest = Join-Path $context $name
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        [IO.File]::Copy((Join-Path $PWD $name),$dest)
    }
    New-Item -ItemType Directory "$context/environnement" | Out-Null
    foreach ($name in 'Dockerfile','Dockerfile.dockerignore','nginx.conf','php.ini','pool.conf','start.sh','worker.sh','health.php') {
        Copy-Item -LiteralPath "environnement/$name" -Destination "$context/environnement/"
    }
    foreach ($target in 'site','web') {
        docker build -f "$context/environnement/Dockerfile" --target $target -t "jdgenest-$($target):$Tag" "$context"
        if ($LASTEXITCODE) { throw "Build failed for $target." }
    }
} finally {
    Pop-Location
    $item = Get-Item -LiteralPath $context
    if ($item.Parent.FullName -eq (Get-Item -LiteralPath $env:TEMP).FullName -and !$item.LinkType -and $item.Name -match '^jdg-build-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $item.FullName -Recurse -Force
    }
}
