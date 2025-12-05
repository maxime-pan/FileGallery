# File Gallery Restore Script
# This script restores the database and uploaded files from backup

param(
    [string]$AppPath = "C:\inetpub\FileGallery",
    [string]$BackupPath = "C:\Backups\FileGallery",
    [string]$BackupTimestamp = "",
    [switch]$Force = $false
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "File Gallery Restore Script" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if running as Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    exit 1
}

# Check if backup path exists
if (!(Test-Path $BackupPath)) {
    Write-Host "ERROR: Backup path not found: $BackupPath" -ForegroundColor Red
    exit 1
}

# List available backups if no timestamp specified
if ([string]::IsNullOrEmpty($BackupTimestamp)) {
    Write-Host "Available backups:" -ForegroundColor Yellow
    Write-Host ""
    
    $backups = Get-ChildItem -Path $BackupPath -Filter "FileGallery_*.db" | 
        Sort-Object CreationTime -Descending |
        Select-Object @{
            Name='Timestamp';
            Expression={$_.BaseName -replace 'FileGallery_',''}
        }, 
        @{Name='Date';Expression={$_.CreationTime.ToString('yyyy-MM-dd HH:mm:ss')}},
        @{Name='Size(MB)';Expression={[math]::Round($_.Length / 1MB, 2)}}
    
    if ($backups.Count -eq 0) {
        Write-Host "No backups found in $BackupPath" -ForegroundColor Red
        exit 1
    }
    
    $backups | Format-Table -AutoSize
    
    Write-Host ""
    $BackupTimestamp = Read-Host "Enter the timestamp of the backup to restore (e.g., 20240101_120000)"
    
    if ([string]::IsNullOrEmpty($BackupTimestamp)) {
        Write-Host "Cancelled." -ForegroundColor Yellow
        exit 0
    }
}

# Verify backup files exist
$dbBackup = Join-Path $BackupPath "FileGallery_$BackupTimestamp.db"
$filesBackupZip = Join-Path $BackupPath "Uploads_$BackupTimestamp.zip"
$filesBackupDir = Join-Path $BackupPath "Uploads_$BackupTimestamp"
$configBackup = Join-Path $BackupPath "Config_$BackupTimestamp"

if (!(Test-Path $dbBackup)) {
    Write-Host "ERROR: Database backup not found: $dbBackup" -ForegroundColor Red
    exit 1
}

Write-Host "Restore Information:" -ForegroundColor Cyan
Write-Host "  Application Path: $AppPath" -ForegroundColor White
Write-Host "  Backup Timestamp: $BackupTimestamp" -ForegroundColor White
Write-Host "  Database Backup: $dbBackup" -ForegroundColor White
if (Test-Path $filesBackupZip) {
    Write-Host "  Files Backup: $filesBackupZip (compressed)" -ForegroundColor White
} elseif (Test-Path $filesBackupDir) {
    Write-Host "  Files Backup: $filesBackupDir (uncompressed)" -ForegroundColor White
} else {
    Write-Host "  Files Backup: Not found" -ForegroundColor Yellow
}
if (Test-Path $configBackup) {
    Write-Host "  Config Backup: $configBackup" -ForegroundColor White
} else {
    Write-Host "  Config Backup: Not found" -ForegroundColor Yellow
}
Write-Host ""

# Confirm restore
if (-not $Force) {
    Write-Host "WARNING: This will overwrite the current application data!" -ForegroundColor Red
    $confirm = Read-Host "Are you sure you want to continue? (YES to confirm)"
    
    if ($confirm -ne "YES") {
        Write-Host "Cancelled." -ForegroundColor Yellow
        exit 0
    }
}

try {
    # Stop IIS site
    Write-Host "`nStopping IIS site..." -ForegroundColor Yellow
    try {
        Import-Module WebAdministration
        $siteName = "FileGallery"
        if (Get-Website -Name $siteName -ErrorAction SilentlyContinue) {
            Stop-Website -Name $siteName -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Write-Host "  ✓ Site stopped" -ForegroundColor Green
        } else {
            Write-Host "  ⚠ Site not found in IIS, continuing..." -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  ⚠ Could not stop IIS site, continuing..." -ForegroundColor Yellow
    }

    # 1. Restore Database
    Write-Host "`nRestoring database..." -ForegroundColor Yellow
    $dbDestination = Join-Path $AppPath "FileGallery.db"
    
    # Backup current database if it exists
    if (Test-Path $dbDestination) {
        $currentBackup = Join-Path $BackupPath "FileGallery_pre-restore_$(Get-Date -Format 'yyyyMMdd_HHmmss').db"
        Copy-Item -Path $dbDestination -Destination $currentBackup -Force
        Write-Host "  ✓ Current database backed up to: $currentBackup" -ForegroundColor Cyan
    }
    
    Copy-Item -Path $dbBackup -Destination $dbDestination -Force
    Write-Host "  ✓ Database restored" -ForegroundColor Green

    # 2. Restore Uploaded Files
    Write-Host "`nRestoring uploaded files..." -ForegroundColor Yellow
    $uploadsDestination = Join-Path $AppPath "wwwroot\uploads"
    
    # Backup current uploads if they exist
    if (Test-Path $uploadsDestination) {
        $currentUploadsBackup = Join-Path $BackupPath "Uploads_pre-restore_$(Get-Date -Format 'yyyyMMdd_HHmmss').zip"
        Compress-Archive -Path $uploadsDestination -DestinationPath $currentUploadsBackup -Force
        Write-Host "  ✓ Current uploads backed up to: $currentUploadsBackup" -ForegroundColor Cyan
    }
    
    # Remove existing uploads
    if (Test-Path $uploadsDestination) {
        Remove-Item -Path $uploadsDestination -Recurse -Force
    }
    
    # Restore from backup
    if (Test-Path $filesBackupZip) {
        # Restore from compressed backup
        Expand-Archive -Path $filesBackupZip -DestinationPath (Join-Path $AppPath "wwwroot") -Force
        Write-Host "  ✓ Files restored from compressed backup" -ForegroundColor Green
    } elseif (Test-Path $filesBackupDir) {
        # Restore from uncompressed backup
        Copy-Item -Path $filesBackupDir -Destination $uploadsDestination -Recurse -Force
        Write-Host "  ✓ Files restored from uncompressed backup" -ForegroundColor Green
    } else {
        Write-Host "  ⚠ No file backup found, skipping..." -ForegroundColor Yellow
    }

    # 3. Restore Configuration (optional)
    if (Test-Path $configBackup) {
        Write-Host "`nRestoring configuration files..." -ForegroundColor Yellow
        
        $configFiles = Get-ChildItem -Path $configBackup -File
        foreach ($file in $configFiles) {
            $destination = Join-Path $AppPath $file.Name
            
            # Backup current config
            if (Test-Path $destination) {
                $currentConfigBackup = "$destination.pre-restore"
                Copy-Item -Path $destination -Destination $currentConfigBackup -Force
            }
            
            Copy-Item -Path $file.FullName -Destination $destination -Force
            Write-Host "  ✓ Restored: $($file.Name)" -ForegroundColor Green
        }
    }

    # 4. Set permissions
    Write-Host "`nSetting folder permissions..." -ForegroundColor Yellow
    try {
        $acl = Get-Acl $AppPath
        $permission = "BUILTIN\IIS_IUSRS", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"
        $accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule $permission
        $acl.SetAccessRule($accessRule)
        Set-Acl $AppPath $acl
        Write-Host "  ✓ Permissions set" -ForegroundColor Green
    } catch {
        Write-Host "  ⚠ Could not set permissions automatically" -ForegroundColor Yellow
        Write-Host "    Please set IIS_IUSRS Full Control manually" -ForegroundColor Yellow
    }

    # Start IIS site
    Write-Host "`nStarting IIS site..." -ForegroundColor Yellow
    try {
        if (Get-Website -Name $siteName -ErrorAction SilentlyContinue) {
            Start-Website -Name $siteName
            Start-Sleep -Seconds 2
            Write-Host "  ✓ Site started" -ForegroundColor Green
        }
    } catch {
        Write-Host "  ⚠ Could not start IIS site automatically" -ForegroundColor Yellow
        Write-Host "    Please start it manually in IIS Manager" -ForegroundColor Yellow
    }

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "✓ Restore completed successfully!" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Please test the application to verify the restore:" -ForegroundColor Yellow
    Write-Host "  1. Browse to the site" -ForegroundColor White
    Write-Host "  2. Verify files are accessible" -ForegroundColor White
    Write-Host "  3. Check admin panel" -ForegroundColor White
    Write-Host "  4. Test file upload" -ForegroundColor White
    Write-Host ""

} catch {
    Write-Host "`n✗ Restore failed!" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    
    # Try to restart the site
    try {
        if (Get-Website -Name $siteName -ErrorAction SilentlyContinue) {
            Start-Website -Name $siteName -ErrorAction SilentlyContinue
        }
    } catch { }
    
    exit 1
}