param(
    [int]$DebounceSeconds = 3
)

$repoPath = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $repoPath

Write-Host "Watching $repoPath for changes... Press Ctrl+C to stop." -ForegroundColor Cyan

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $repoPath
$watcher.Filter = "Dynamic_Island.cpp"
$watcher.NotifyFilter = [System.IO.NotifyFilters]::LastWrite -bor [System.IO.NotifyFilters]::FileName
$watcher.EnableRaisingEvents = $true

$lastChange = [DateTime]::MinValue
$pending = $false

$action = {
    $script:lastChange = Get-Date
    $script:pending = $true
}

Register-ObjectEvent $watcher "Changed" -Action $action | Out-Null
Register-ObjectEvent $watcher "Created" -Action $action | Out-Null

try {
    while ($true) {
        Start-Sleep -Seconds 1
        if ($pending -and ((Get-Date) - $lastChange).TotalSeconds -ge $DebounceSeconds) {
            $pending = $false
            $status = git status --porcelain
            if ($status) {
                $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                git add Dynamic_Island.cpp
                git commit -m "Auto-sync: $timestamp" | Out-Null
                $remote = git remote
                if ($remote) {
                    git push origin main
                    if ($LASTEXITCODE -eq 0) {
                        Write-Host "[$timestamp] Pushed changes to origin/main." -ForegroundColor Green
                    } else {
                        Write-Host "[$timestamp] Push failed (check network/auth)." -ForegroundColor Red
                    }
                } else {
                    Write-Host "[$timestamp] Committed locally (no git remote 'origin' set yet)." -ForegroundColor Yellow
                }
            }
        }
    }
} finally {
    Get-EventSubscriber | Unregister-Event
    $watcher.Dispose()
}
