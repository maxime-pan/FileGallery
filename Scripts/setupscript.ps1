# File Gallery IIS Setup Script
# Run this script as Administrator on Windows Server

param(
    [string]$SiteName = "FileGallery",
    [string]$AppPoolName = "FileGalleryAppPool",
    [string]$PhysicalPath = "C:\inetpub\FileGallery",
    [int]$Port = 80,
    [string]$HostName = ""
)

Write-Host "=== File Gallery IIS Setup Script ===" -ForegroundColor Cyan
Write-Host ""

# Check if running as Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    exit 1
}

# Import WebAdministration module
Import-Module WebAdministration -ErrorAction Stop

Write-Host "Step 1: Creating directory structure..." -ForegroundColor Yellow
if (-not (Test-Path $PhysicalPath)) {
    New-Item -Path $PhysicalPath -ItemType Directory -Force | Out-Null
    Write-Host "  Created: $PhysicalPath" -ForegroundColor Green
}

# Create wwwroot and upload directories
$wwwrootPath = Join-Path $PhysicalPath "wwwroot"
$uploadsPath = Join-Path $wwwrootPath "uploads"
$filesPath = Join-Path $uploadsPath "files"
$anonymousPath = Join-Path $uploadsPath "anonymous"

@($wwwrootPath, $uploadsPath, $filesPath, $anonymousPath) | ForEach-Object {
    if (-not (Test-Path $_)) {
        New-Item -Path $_ -ItemType Directory -Force | Out-Null
        Write-Host "  Created: $_" -ForegroundColor Green
    }
}

Write-Host "`nStep 2: Setting folder permissions..." -ForegroundColor Yellow
try {
    # Set permissions for IIS_IUSRS
    $acl = Get-Acl $PhysicalPath
    $permission = "BUILTIN\IIS_IUSRS", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"
    $accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule $permission
    $acl.SetAccessRule($accessRule)
    Set-Acl $PhysicalPath $acl
    Write-Host "  Permissions set for IIS_IUSRS" -ForegroundColor Green
} catch {
    Write-Host "  WARNING: Could not set permissions. Please set manually." -ForegroundColor Yellow
}

Write-Host "`nStep 3: Creating Application Pool..." -ForegroundColor Yellow
if (Test-Path "IIS:\AppPools\$AppPoolName") {
    Write-Host "  Application pool '$AppPoolName' already exists" -ForegroundColor Yellow
} else {
    New-WebAppPool -Name $AppPoolName | Out-Null
    Set-ItemProperty "IIS:\AppPools\$AppPoolName" -Name managedRuntimeVersion -Value ""
    Set-ItemProperty "IIS:\AppPools\$AppPoolName" -Name startMode -Value "AlwaysRunning"
    Write-Host "  Created application pool: $AppPoolName" -ForegroundColor Green
}

Write-Host "`nStep 4: Creating Website..." -ForegroundColor Yellow
if (Test-Path "IIS:\Sites\$SiteName") {
    Write-Host "  Website '$SiteName' already exists. Updating configuration..." -ForegroundColor Yellow
    Set-ItemProperty "IIS:\Sites\$SiteName" -Name physicalPath -Value $PhysicalPath
    Set-ItemProperty "IIS:\Sites\$SiteName" -Name applicationPool -Value $AppPoolName
} else {
    if ($HostName) {
        New-Website -Name $SiteName -PhysicalPath $PhysicalPath -ApplicationPool $AppPoolName -Port $Port -HostHeader $HostName | Out-Null
    } else {
        New-Website -Name $SiteName -PhysicalPath $PhysicalPath -ApplicationPool $AppPoolName -Port $Port | Out-Null
    }
    Write-Host "  Created website: $SiteName" -ForegroundColor Green
}

Write-Host "`nStep 5: Configuring Authentication..." -ForegroundColor Yellow
try {
    Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/windowsAuthentication" -Name enabled -Value $true -PSPath "IIS:\" -Location $SiteName
    Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/anonymousAuthentication" -Name enabled -Value $true -PSPath "IIS:\" -Location $SiteName
    Write-Host "  Windows Authentication: Enabled" -ForegroundColor Green
    Write-Host "  Anonymous Authentication: Enabled" -ForegroundColor Green
} catch {
    Write-Host "  WARNING: Could not configure authentication. Please configure manually in IIS." -ForegroundColor Yellow
}

Write-Host "`nStep 6: Configuring Request Filtering..." -ForegroundColor Yellow
try {
    # Set max content length to 100MB
    Set-WebConfigurationProperty -Filter "/system.webServer/security/requestFiltering/requestLimits" -Name maxAllowedContentLength -Value 104857600 -PSPath "IIS:\" -Location $SiteName
    Write-Host "  Max upload size set to 100MB" -ForegroundColor Green
} catch {
    Write-Host "  WARNING: Could not configure request filtering. Please configure manually." -ForegroundColor Yellow
}

Write-Host "`nStep 7: Stopping and starting site..." -ForegroundColor Yellow
try {
    Stop-Website -Name $SiteName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Start-Website -Name $SiteName
    Write-Host "  Site started successfully" -ForegroundColor Green
} catch {
    Write-Host "  WARNING: Could not restart site. Please start manually in IIS." -ForegroundColor Yellow
}

Write-Host "`n=== Setup Complete ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "1. Copy your published application files to: $PhysicalPath"
Write-Host "2. Ensure web.config is in the root directory"
Write-Host "3. Verify .NET 8.0 Hosting Bundle is installed"
Write-Host "4. Browse to: http://localhost:$Port$(if($HostName){" (Host: $HostName"})"
Write-Host "5. Access admin panel at: http://localhost:$Port/Admin$(if($HostName){" (Host: $HostName"})"
Write-Host ""
Write-Host "Installation Path: $PhysicalPath" -ForegroundColor Green
Write-Host "Site Name: $SiteName" -ForegroundColor Green
Write-Host "App Pool: $AppPoolName" -ForegroundColor Green
Write-Host "Port: $Port" -ForegroundColor Green
if ($HostName) {
    Write-Host "Host Name: $HostName" -ForegroundColor Green
}
Write-Host ""
Write-Host "For troubleshooting, check logs in: $PhysicalPath\logs" -ForegroundColor Cyan