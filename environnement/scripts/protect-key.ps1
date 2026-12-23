$ErrorActionPreference = 'Stop'
try {
    $key = [Console]::ReadLine()
    if ($key -cnotmatch '^base64:[A-Za-z0-9+/]{43}=$') { exit 1 }
    $secure = ConvertTo-SecureString -String $key -AsPlainText -Force
    try { [Console]::Write((ConvertFrom-SecureString -SecureString $secure)) }
    finally { $secure.Dispose() }
} catch { exit 1 }
