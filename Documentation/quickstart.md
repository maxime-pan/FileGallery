# File Gallery - Quick Start Guide

## For Developers

### Prerequisites
- Visual Studio 2022 or VS Code
- .NET 8.0 SDK
- Windows OS (for Windows Authentication testing)

### Run Locally

1. **Open the solution**:
   ```bash
   # Open with Visual Studio
   start FileGallery.sln
   
   # Or with VS Code
   code .
   ```

2. **Restore packages**:
   ```bash
   dotnet restore
   ```

3. **Run the application**:
   ```bash
   dotnet run
   ```

4. **Access the application**:
   - Main site: `https://localhost:5001` or `http://localhost:5000`
   - Admin panel: `https://localhost:5001/Admin`

### First Time Setup (Development)

The application will automatically:
- Create the SQLite database (`FileGallery.db`)
- Seed initial settings
- Create a default "General" category

### Testing Windows Authentication Locally

1. Edit `Properties/launchSettings.json`:
   ```json
   "windowsAuthentication": true,
   "anonymousAuthentication": true
   ```

2. Run from Visual Studio (not `dotnet run`)

---

## For System Administrators

### Quick Deployment Steps

1. **Install Prerequisites**:
   - Download and install [.NET 8.0 Hosting Bundle](https://dotnet.microsoft.com/download/dotnet/8.0)
   - Restart IIS: `iisreset`

2. **Build the Application**:
   ```bash
   cd FileGallery
   dotnet publish -c Release -o ./publish
   ```

3. **Copy Files to Server**:
   - Copy `publish` folder contents to: `C:\inetpub\FileGallery`
   - Ensure `web.config` is present

4. **Run Setup Script** (as Administrator):
   ```powershell
   cd C:\inetpub\FileGallery
   .\Setup-FileGallery.ps1
   ```

5. **Access the Site**:
   - Browse to: `http://localhost`
   - Admin panel: `http://localhost/Admin`

### Manual Setup (Alternative)

If you prefer manual setup or the script fails:

1. **Create Application Pool**:
   - Open IIS Manager
   - Add Application Pool: `FileGalleryAppPool`
   - .NET CLR version: **No Managed Code**

2. **Create Website**:
   - Add Website: `FileGallery`
   - Physical path: `C:\inetpub\FileGallery`
   - Application pool: `FileGalleryAppPool`
   - Port: `80`

3. **Set Permissions**:
   - Right-click folder → Properties → Security
   - Add `IIS_IUSRS` with Full Control

4. **Enable Authentication**:
   - Select site → Authentication
   - Enable Windows Authentication
   - Enable Anonymous Authentication

---

## Common Tasks

### Change Port
Edit binding in IIS Manager or use:
```powershell
.\Setup-FileGallery.ps1 -Port 8080
```

### Change Installation Path
```powershell
.\Setup-FileGallery.ps1 -PhysicalPath "D:\WebSites\FileGallery"
```

### Enable AD-Only Access
1. Go to Admin Panel → Settings
2. Set "Windows AD Authentication" to "AD Users Only"
3. Save

### Increase Upload Size
1. Go to Admin Panel → Settings
2. Adjust "Maximum Upload Size (MB)"
3. Save

### Add Allowed File Types
1. Go to Admin Panel → Settings
2. Edit "Allowed File Extensions"
3. Add comma-separated extensions (e.g., `.mp4,.avi`)
4. Save

---

## Troubleshooting Quick Fixes

### 500 Error
```powershell
# Check if .NET 8.0 is installed
dotnet --list-runtimes

# Restart IIS
iisreset

# Check application logs
cd C:\inetpub\FileGallery\logs
dir *.log
```

### Database Won't Create
```powershell
# Grant write permissions
icacls "C:\inetpub\FileGallery" /grant "IIS_IUSRS:(OI)(CI)F" /T
```

### Files Won't Upload
```powershell
# Create upload directories
mkdir C:\inetpub\FileGallery\wwwroot\uploads\files
mkdir C:\inetpub\FileGallery\wwwroot\uploads\anonymous

# Grant write permissions
icacls "C:\inetpub\FileGallery\wwwroot\uploads" /grant "IIS_IUSRS:(OI)(CI)F" /T
```

### Authentication Not Working
1. IIS Manager → Site → Authentication
2. Enable Windows Authentication
3. Ensure PC is on domain
4. Add site to IE/Edge Intranet zone:
   - Internet Options → Security → Local Intranet → Sites

---

## File Locations

| Item | Path |
|------|------|
| Application | `C:\inetpub\FileGallery` |
| Database | `C:\inetpub\FileGallery\FileGallery.db` |
| Uploaded Files | `C:\inetpub\FileGallery\wwwroot\uploads\files` |
| Anonymous Uploads | `C:\inetpub\FileGallery\wwwroot\uploads\anonymous` |
| Application Logs | `C:\inetpub\FileGallery\logs` |
| IIS Logs | `C:\inetpub\logs\LogFiles` |

---

## Default Admin Credentials

**The admin panel uses Windows Authentication.**

- Any domain user can access the admin panel
- To restrict, configure IIS URL Authorization

---

## Support

- **Full Documentation**: See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)
- **README**: See [README.md](README.md)
- **Check Logs**: `C:\inetpub\FileGallery\logs\`

---

## Quick Commands Reference

```powershell
# Install IIS (if not installed)
Install-WindowsFeature -name Web-Server -IncludeManagementTools

# Restart IIS
iisreset

# Stop website
Stop-Website -Name "FileGallery"

# Start website
Start-Website -Name "FileGallery"

# Check .NET version
dotnet --version

# Build for production
dotnet publish -c Release -o ./publish

# Grant permissions
icacls "C:\inetpub\FileGallery" /grant "IIS_IUSRS:(OI)(CI)F" /T
```

---

**You're all set!** The File Gallery should now be running. Access it via your configured URL and start managing your files.