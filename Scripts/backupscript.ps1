# File Gallery Backup Script
# This script backs up the database and uploaded files

param(
    [string]$AppPath = "C:\inetpub\FileGallery",
    [string]$BackupPath = "C:\Backups\FileGallery",
    [int]$RetentionDays = 30,
    [switch]$CompressFiles = $true
)

# Configuration
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = Join-Path $BackupPath "backup_log.txt"

# Function to write log
function Write-Log {
    param([string]$Message)
    $logMessage = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $Message"
    Write-Host $logMessage
    Add-Content -Path $logFile -Value $logMessage
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "File Gallery Backup Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

try {
    # Create backup directory if it doesn't exist
    if (!(Test-Path $BackupPath)) {
        New-Item -Path $BackupPath -ItemType Directory -Force | Out-Null
        Write-Log "Created backup directory: $BackupPath"
    }

    # 1. Backup Database
    Write-Host "Backing up database..." -ForegroundColor Yellow
    $dbSource = Join-Path $AppPath "FileGallery.db"
    $dbBackup = Join-Path $BackupPath "FileGallery_$timestamp.db"
    
    if (Test-Path $dbSource) {
        Copy-Item -Path $dbSource -Destination $dbBackup -Force
        $dbSize = (Get-Item $dbBackup).Length / 1MB
        Write-Log "Database backed up successfully: $dbBackup (Size: $($dbSize.ToString('N2')) MB)"
        Write-Host "  ✓ Database backup complete" -ForegroundColor Green
    } else {
        Write-Log "WARNING: Database file not found at $dbSource"
        Write-Host "  ⚠ Database file not found!" -ForegroundColor Yellow
    }

    # 2. Backup Uploaded Files
    Write-Host "Backing up uploaded files..." -ForegroundColor Yellow
    $filesSource = Join-Path $AppPath "wwwroot\uploads"
    
    if (Test-Path $filesSource) {
        if ($CompressFiles) {
            # Create compressed archive
            $filesBackup = Join-Path $BackupPath "Uploads_$timestamp.zip"
            Compress-Archive -Path $filesSource -DestinationPath $filesBackup -Force
            $filesSize = (Get-Item $filesBackup).Length / 1MB
            Write-Log "Files backed up (compressed): $filesBackup (Size: $($filesSize.ToString('N2')) MB)"
            Write-Host "  ✓ Files backup complete (compressed)" -ForegroundColor Green
        } else {
            # Copy files without compression
            $filesBackup = Join-Path $BackupPath "Uploads_$timestamp"
            Copy-Item -Path $filesSource -Destination $filesBackup -Recurse -Force
            $filesSize = (Get-ChildItem -Path $filesBackup -Recurse | Measure-Object -Property Length -Sum).Sum / 1MB
            Write-Log "Files backed up (uncompressed): $filesBackup (Size: $($filesSize.ToString('N2')) MB)"
            Write-Host "  ✓ Files backup complete" -ForegroundColor Green
        }
    } else {
        Write-Log "WARNING: Uploads folder not found at $filesSource"
        Write-Host "  ⚠ Uploads folder not found!" -ForegroundColor Yellow
    }

    # 3. Backup Configuration Files
    Write-Host "Backing up configuration..." -ForegroundColor Yellow
    $configBackup = Join-Path $BackupPath "Config_$timestamp"
    New-Item -Path $configBackup -ItemType Directory -Force | Out-Null
    
    $configFiles = @(
        "appsettings.json",
        "appsettings.Production.json",
        "web.config"
    )
    
    foreach ($file in $configFiles) {
        $source = Join-Path $AppPath $file
        if (Test-Path $source) {
            Copy-Item -Path $source -Destination $configBackup -Force
            Write-Log "Config file backed up: $file"
        }
    }
    Write-Host "  ✓ Configuration backup complete" -ForegroundColor Green

    # 4. Clean up old backups
    Write-Host "`nCleaning up old backups (older than $RetentionDays days)..." -ForegroundColor Yellow
    $cutoffDate = (Get-Date).AddDays(-$RetentionDays)
    
    # Clean old database backups
    $oldDbBackups = Get-ChildItem -Path $BackupPath -Filter "FileGallery_*.db" | 
        Where-Object { $_.CreationTime -lt $cutoffDate }
    
    foreach ($oldBackup in $oldDbBackups) {
        Remove-Item $oldBackup.FullName -Force
        Write-Log "Deleted old database backup: $($oldBackup.Name)"
    }
    
    # Clean old file backups
    $oldFileBackups = Get-ChildItem -Path $BackupPath -Filter "Uploads_*" | 
        Where-Object { $_.CreationTime -lt $cutoffDate }
    
    foreach ($oldBackup in $oldFileBackups) {
        if ($oldBackup.PSIsContainer) {
            Remove-Item $oldBackup.FullName -Recurse -Force
        } else {
            Remove-Item $oldBackup.FullName -Force
        }
        Write-Log "Deleted old file backup: $($oldBackup.Name)"
    }
    
    # Clean old config backups
    $oldConfigBackups = Get-ChildItem -Path $BackupPath -Filter "Config_*" -Directory | 
        Where-Object { $_.CreationTime -lt $cutoffDate }
    
    foreach ($oldBackup in $oldConfigBackups) {
        Remove-Item $oldBackup.FullName -Recurse -Force
        Write-Log "Deleted old config backup: $($oldBackup.Name)"
    }
    
    $deletedCount = $oldDbBackups.Count + $oldFileBackups.Count + $oldConfigBackups.Count
    Write-Host "  ✓ Cleaned up $deletedCount old backup(s)" -ForegroundColor Green

    # 5. Generate backup summary
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "Backup Summary" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Backup Location: $BackupPath" -ForegroundColor White
    Write-Host "Timestamp: $timestamp" -ForegroundColor White
    
    # Calculate total backup size
    $totalSize = 0
    if (Test-Path $dbBackup) {
        $totalSize += (Get-Item $dbBackup).Length
    }
    if (Test-Path $filesBackup) {
        if ($CompressFiles) {
            $totalSize += (Get-Item $filesBackup).Length
        } else {
            $totalSize += (Get-ChildItem -Path $filesBackup -Recurse | Measure-Object -Property Length -Sum).Sum
        }
    }
    
    Write-Host "Total Backup Size: $([math]::Round($totalSize / 1MB, 2)) MB" -ForegroundColor White
    
    # List all backups
    $allBackups = Get-ChildItem -Path $BackupPath -Include "FileGallery_*.db", "Uploads_*", "Config_*" -Recurse | 
        Select-Object Name, CreationTime, @{Name="Size(MB)";Expression={[math]::Round($_.Length / 1MB, 2)}}
    
    Write-Host "`nExisting Backups:" -ForegroundColor White
    $allBackups | Format-Table -AutoSize

    Write-Log "Backup completed successfully. Total size: $([math]::Round($totalSize / 1MB, 2)) MB"
    Write-Host "`n✓ Backup completed successfully!" -ForegroundColor Green

} catch {
    Write-Log "ERROR: Backup failed - $($_.Exception.Message)"
    Write-Host "`n✗ Backup failed!" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

Write-Host "`nLog file: $logFile" -ForegroundColor Cyan
Write-Host ""