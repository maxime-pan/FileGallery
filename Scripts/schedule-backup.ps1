# Schedule File Gallery Backup Task
# This script creates a Windows Scheduled Task to run backups automatically

param(
    [string]$BackupScriptPath = CScriptsBackup-FileGallery.ps1,
    [string]$BackupTime = 0200,  # 200 AM
    [ValidateSet(Daily, Weekly, Monthly)]
    [string]$Frequency = Daily,
    [string]$TaskName = FileGallery Backup
)

Write-Host ======================================== -ForegroundColor Cyan
Write-Host Schedule File Gallery Backup Task -ForegroundColor Cyan
Write-Host ======================================== -ForegroundColor Cyan
Write-Host 

# Check if running as Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]Administrator)) {
    Write-Host ERROR This script must be run as Administrator! -ForegroundColor Red
    exit 1
}

# Verify backup script exists
if (!(Test-Path $BackupScriptPath)) {
    Write-Host ERROR Backup script not found at $BackupScriptPath -ForegroundColor Red
    Write-Host 
    Write-Host Please ensure Backup-FileGallery.ps1 is located at the specified path. -ForegroundColor Yellow
    exit 1
}

Write-Host Configuration -ForegroundColor Yellow
Write-Host   Task Name $TaskName -ForegroundColor White
Write-Host   Backup Script $BackupScriptPath -ForegroundColor White
Write-Host   Frequency $Frequency -ForegroundColor White
Write-Host   Time $BackupTime -ForegroundColor White
Write-Host 

$confirm = Read-Host Create scheduled task (YN)
if ($confirm -ne 'Y') {
    Write-Host Cancelled. -ForegroundColor Yellow
    exit 0
}

try {
    # Remove existing task if it exists
    $existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($existingTask) {
        Write-Host Removing existing task... -ForegroundColor Yellow
        Unregister-ScheduledTask -TaskName $TaskName -Confirm$false
        Write-Host   ✓ Existing task removed -ForegroundColor Green
    }

    # Create action
    $action = New-ScheduledTaskAction -Execute PowerShell.exe `
        -Argument -NoProfile -ExecutionPolicy Bypass -File `$BackupScriptPath`

    # Create trigger based on frequency
    switch ($Frequency) {
        Daily {
            $trigger = New-ScheduledTaskTrigger -Daily -At $BackupTime
        }
        Weekly {
            # Sunday at specified time
            $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At $BackupTime
        }
        Monthly {
            # First day of month at specified time
            $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At $BackupTime -WeeksInterval 4
        }
    }

    # Create principal (run as SYSTEM)
    $principal = New-ScheduledTaskPrincipal -UserId SYSTEM -LogonType ServiceAccount -RunLevel Highest

    # Create settings
    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable `
        -RunOnlyIfNetworkAvailable `
        -MultipleInstances IgnoreNew

    # Register the task
    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger $trigger `
        -Principal $principal `
        -Settings $settings `
        -Description Automated backup of File Gallery database and uploaded files  Out-Null

    Write-Host `n✓ Scheduled task created successfully! -ForegroundColor Green
    Write-Host 
    Write-Host Task Details -ForegroundColor Cyan
    Write-Host   Name $TaskName -ForegroundColor White
    Write-Host   Schedule $Frequency at $BackupTime -ForegroundColor White
    Write-Host   Runs as SYSTEM -ForegroundColor White
    Write-Host 
    Write-Host To manage this task -ForegroundColor Yellow
    Write-Host   - Open Task Scheduler (taskschd.msc) -ForegroundColor White
    Write-Host   - Navigate to Task Scheduler Library -ForegroundColor White
    Write-Host   - Find '$TaskName' -ForegroundColor White
    Write-Host 
    Write-Host To test the task immediately -ForegroundColor Yellow
    Write-Host   Start-ScheduledTask -TaskName '$TaskName' -ForegroundColor Cyan
    Write-Host 

    # Ask if user wants to test now
    $testNow = Read-Host Would you like to test the backup now (YN)
    if ($testNow -eq 'Y') {
        Write-Host `nRunning backup task... -ForegroundColor Yellow
        Start-ScheduledTask -TaskName $TaskName
        Write-Host Task started. Check the backup location for results. -ForegroundColor Green
        Write-Host Note The task runs in the background. Monitor Task Scheduler for status. -ForegroundColor Cyan
    }

} catch {
    Write-Host `n✗ Failed to create scheduled task! -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

Write-Host 
Write-Host ======================================== -ForegroundColor Cyan
Write-Host Additional Backup Tasks You Can Create -ForegroundColor Yellow
Write-Host ======================================== -ForegroundColor Cyan
Write-Host 
Write-Host Weekly Backup (Sundays at 3 AM) -ForegroundColor White
Write-Host   .Schedule-FileGalleryBackup.ps1 -Frequency Weekly -BackupTime '0300' -TaskName 'FileGallery Weekly Backup' -ForegroundColor Cyan
Write-Host 
Write-Host Monthly Backup (1st of month at 4 AM) -ForegroundColor White
Write-Host   .Schedule-FileGalleryBackup.ps1 -Frequency Monthly -BackupTime '0400' -TaskName 'FileGallery Monthly Backup' -ForegroundColor Cyan
Write-Host 