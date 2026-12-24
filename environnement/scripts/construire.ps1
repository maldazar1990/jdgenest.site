param(
    [ValidatePattern('^[a-z0-9][a-z0-9_.-]+$')]
    [string]$Tag = 'dev',

    [switch]$Pull,
    [switch]$NoCache,

    [ValidateSet('assets', 'deps')]
    [string]$NoCacheFilter
)

$ErrorActionPreference = 'Stop'

# Install development dependencies only for the dev tag.
$installDev = if ($Tag -eq 'dev') { 'true' } else { 'false' }

# Stage only build inputs in a regular directory.
# BuildKit can reject OneDrive reparse points.
Push-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))

$context = Join-Path $env:TEMP (
    'jdg-build-' + [guid]::NewGuid().ToString('N')
)

try {
    New-Item -ItemType Directory -Path $context | Out-Null

    $files = git -c core.quotePath=false ls-files `
        --cached --others --exclude-standard -- code

    if ($LASTEXITCODE) {
        throw 'Cannot list project files.'
    }

    foreach ($name in $files) {
        if ($name -notmatch '^code/(artisan$|composer\.(json|lock)$|package\.json$|pnpm-(workspace|lock)\.yaml$|vite\.config\.js$|app/.*\.php$|bootstrap/app\.php$|config/[^/]+\.php$|routes/[^/]+\.php$|database/migrations/.*\.php$|lang/.*\.(json|php)$|resources/.*\.(php|js|css|scss)$|public/(index\.php|vendor/.*\.(js|css|json)|front/js/app\.js)$)') {
            continue
        }

        if (
            $name -match '/images/|/\.env' -or
            !(Test-Path -LiteralPath $name -PathType Leaf)
        ) {
            continue
        }

        $dest = Join-Path $context $name

        [void][IO.Directory]::CreateDirectory(
            [IO.Path]::GetDirectoryName($dest)
        )

        [IO.File]::Copy(
            (Join-Path $PWD $name),
            $dest
        )
    }

    New-Item -ItemType Directory `
        "$context/environnement" | Out-Null

    $environmentFiles = @(
        'Dockerfile'
        'Dockerfile.dockerignore'
        'config/nginx.conf'
        'config/php.ini'
        'config/pool.conf'
        'scripts/start.sh'
        'scripts/worker.sh'
        'scripts/health.php'
    )

    foreach ($name in $environmentFiles) {
        $destination = Join-Path "$context/environnement" $name

        [void][IO.Directory]::CreateDirectory(
            [IO.Path]::GetDirectoryName($destination)
        )

        Copy-Item `
            -LiteralPath "environnement/$name" `
            -Destination $destination
    }

    foreach ($target in 'site', 'web') {
        $buildArgs = @(
            'build'
            '--build-arg'
            "INSTALL_DEV=$installDev"
        )

        if ($Pull) {
            $buildArgs += '--pull'
        }

        if ($NoCache) {
            $buildArgs += '--no-cache'
        }

        # Both targets share the assets and deps stages.
        # Reuse the refreshed layers for web.
        if ($NoCacheFilter -and $target -eq 'site') {
            $buildArgs += @(
                '--no-cache-filter'
                $NoCacheFilter
            )
        }

        $buildArgs += @(
            '-f'
            "$context/environnement/Dockerfile"
            '--target'
            $target
            '-t'
            "jdgenest-$($target):$Tag"
            $context
        )

        Write-Host ""
        Write-Host "Building: jdgenest-$($target):$Tag"
        Write-Host "INSTALL_DEV=$installDev"
        Write-Host ""

        docker @buildArgs

        if ($LASTEXITCODE) {
            throw "Build failed for $target."
        }
    }
}
finally {
    Pop-Location

    if (Test-Path -LiteralPath $context -PathType Container) {
        $item = Get-Item -LiteralPath $context

        if (
            $item.Parent.FullName -eq
                (Get-Item -LiteralPath $env:TEMP).FullName -and
            !$item.LinkType -and
            $item.Name -match '^jdg-build-[a-f0-9]{32}$'
        ) {
            Remove-Item `
                -LiteralPath $item.FullName `
                -Recurse `
                -Force
        }
    }
}