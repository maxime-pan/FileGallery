# Clean Deployment Script for File Gallery

param(
    [string]$ProjectPath = "C:\project\FileGallery",
    [string]$DeployPath = "C:\inetpub\FileGallery",
    [string]$SiteName = "FileGallery"
)

Write-Host "File Gallery Clean Deployment" -ForegroundColor Cyan
Write-Host "=============================" -ForegroundColor Cyan

# Check admin privileges
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: Must run as Administrator!" -ForegroundColor Red
    exit 1
}

Set-Location $ProjectPath

# Step 1: Clean old build artifacts
Write-Host "`n[1/6] Cleaning old builds..." -ForegroundColor Yellow
if (Test-Path ".\publish") {
    Remove-Item ".\publish" -Recurse -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
}
if (Test-Path ".\bin") {
    Remove-Item ".\bin" -Recurse -Force -ErrorAction SilentlyContinue
}
if (Test-Path ".\obj") {
    Remove-Item ".\obj" -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "  Cleaned" -ForegroundColor Green

# Step 2: Stop IIS Site
Write-Host "`n[2/6] Stopping IIS site..." -ForegroundColor Yellow
try {
    Import-Module WebAdministration -ErrorAction Stop
    if (Get-Website -Name $SiteName -ErrorAction SilentlyContinue) {
        Stop-Website -Name $SiteName
        Start-Sleep -Seconds 2
        Write-Host "  Site stopped" -ForegroundColor Green
    } else {
        Write-Host "  Site not found (will be created)" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  Could not stop site" -ForegroundColor Yellow
}

# Step 3: Backup database
Write-Host "`n[3/6] Backing up database..." -ForegroundColor Yellow
$dbPath = Join-Path $DeployPath "FileGallery.db"
if (Test-Path $dbPath) {
    $backupPath = "$DeployPath.backup.$(Get-Date -Format 'yyyyMMdd_HHmmss')"
    New-Item -Path $backupPath -ItemType Directory -Force | Out-Null
    Copy-Item $dbPath -Destination $backupPath -Force
    Write-Host "  Database backed up to: $backupPath" -ForegroundColor Green
} else {
    Write-Host "  No database to backup" -ForegroundColor Cyan
}

# Step 4: Build and Publish
Write-Host "`n[4/6] Building and publishing..." -ForegroundColor Yellow
dotnet clean --verbosity quiet
dotnet publish FileGallery.csproj -c Release -o "./publish" --verbosity quiet

if ($LASTEXITCODE -ne 0) {
    Write-Host "  Build failed!" -ForegroundColor Red
    exit 1
}
Write-Host "  Build successful" -ForegroundColor Green

# Step 5: Deploy files
Write-Host "`n[5/6] Deploying files..." -ForegroundColor Yellow

# Create deployment directory if needed
if (!(Test-Path $DeployPath)) {
    New-Item -Path $DeployPath -ItemType Directory -Force | Out-Null
}

# Copy all published files
Copy-Item -Path ".\publish\*" -Destination $DeployPath -Recurse -Force -ErrorAction Stop

# Restore database if we backed it up and it doesn't exist in new deployment
if (Test-Path "$DeployPath.backup.*") {
    $latestBackup = Get-ChildItem "$DeployPath.backup.*" -Directory | 
        Sort-Object CreationTime -Descending | 
        Select-Object -First 1
    
    $backupDb = Join-Path $latestBackup.FullName "FileGallery.db"
    if ((Test-Path $backupDb) -and !(Test-Path $dbPath)) {
        Copy-Item $backupDb -Destination $dbPath -Force
        Write-Host "  Restored database from backup" -ForegroundColor Cyan
    }
}

# Create upload directories
$uploadDirs = @(
    "wwwroot\uploads\files",
    "wwwroot\uploads\anonymous",
    "logs"
)
foreach ($dir in $uploadDirs) {
    $fullPath = Join-Path $DeployPath $dir
    if (!(Test-Path $fullPath)) {
        New-Item -Path $fullPath -ItemType Directory -Force | Out-Null
    }
}

Write-Host "  Files deployed" -ForegroundColor Green

# Step 6: Set permissions and start
Write-Host "`n[6/6] Setting permissions and starting site..." -ForegroundColor Yellow

# Set permissions
$acl = Get-Acl $DeployPath
$permission = "BUILTIN\IIS_IUSRS","FullControl","ContainerInherit,ObjectInherit","None","Allow"
$accessRule = New-Object System.Security.AccessControl.FileSystemAccessRule $permission
$acl.SetAccessRule($accessRule)
Set-Acl $DeployPath $acl

# Start site
try {
    if (Get-Website -Name $SiteName -ErrorAction SilentlyContinue) {
        Start-Website -Name $SiteName
        Write-Host "  Site started" -ForegroundColor Green
    } else {
        Write-Host "  Site not found in IIS" -ForegroundColor Yellow
        Write-Host "  Please run Setup-FileGallery.ps1 first" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  Could not start site" -ForegroundColor Yellow
}

# Clean up old publish folder
Write-Host "`nCleaning up..." -ForegroundColor Yellow
if (Test-Path ".\publish") {
    Remove-Item ".\publish" -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "`n=============================" -ForegroundColor Cyan
Write-Host "Deployment Complete!" -ForegroundColor Green
Write-Host "=============================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Deployment Path: $DeployPath" -ForegroundColor White
Write-Host ""
Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "1. Configure authentication in IIS Manager:" -ForegroundColor White
Write-Host "   - Open IIS Manager" -ForegroundColor Gray
Write-Host "   - Select FileGallery site" -ForegroundColor Gray
Write-Host "   - Double-click Authentication" -ForegroundColor Gray
Write-Host "   - Enable Windows Authentication" -ForegroundColor Gray
Write-Host "   - Enable Anonymous Authentication" -ForegroundColor Gray
Write-Host ""
Write-Host "2. Test the site:" -ForegroundColor White
Write-Host "   - Browse to http://localhost" -ForegroundColor Gray
Write-Host "   - Admin panel: http://localhost/Admin" -ForegroundColor Gray
Write-Host ""

# Test site
Write-Host "Testing site..." -ForegroundColor Yellow
Start-Sleep -Seconds 2
try {
    $response = Invoke-WebRequest -Uri "http://localhost" -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
    Write-Host " Site is responding! Status: $($response.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host " Site not responding yet" -ForegroundColor Yellow
    Write-Host "Check IIS Manager and ensure site is started" -ForegroundColor Gray
}