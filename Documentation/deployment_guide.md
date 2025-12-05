# File Gallery - Deployment Guide for Windows Server + IIS

## Prerequisites

1. **Windows Server** (2016 or later)
2. **.NET 8.0 Runtime** (ASP.NET Core Runtime)
3. **IIS** (Internet Information Services) with ASP.NET Core Module
4. **Active Directory** (Optional - for AD authentication)

## Step 1: Install Required Components

### 1.1 Install .NET 8.0 Hosting Bundle

1. Download the .NET 8.0 Hosting Bundle from Microsoft:
   - Visit: https://dotnet.microsoft.com/download/dotnet/8.0
   - Download "Hosting Bundle" for Windows
2. Run the installer
3. Restart IIS after installation:
   ```
   net stop was /y
   net start w3svc
   ```

### 1.2 Enable IIS Features

Open PowerShell as Administrator and run:

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName IIS-WebServerRole
Enable-WindowsOptionalFeature -Online -FeatureName IIS-WebServer
Enable-WindowsOptionalFeature -Online -FeatureName IIS-CommonHttpFeatures
Enable-WindowsOptionalFeature -Online -FeatureName IIS-HttpErrors
Enable-WindowsOptionalFeature -Online -FeatureName IIS-ApplicationDevelopment
Enable-WindowsOptionalFeature -Online -FeatureName IIS-NetFxExtensibility45
Enable-WindowsOptionalFeature -Online -FeatureName IIS-HealthAndDiagnostics
Enable-WindowsOptionalFeature -Online -FeatureName IIS-HttpLogging
Enable-WindowsOptionalFeature -Online -FeatureName IIS-Security
Enable-WindowsOptionalFeature -Online -FeatureName IIS-RequestFiltering
Enable-WindowsOptionalFeature -Online -FeatureName IIS-Performance
Enable-WindowsOptionalFeature -Online -FeatureName IIS-WebServerManagementTools
Enable-WindowsOptionalFeature -Online -FeatureName IIS-ManagementConsole
Enable-WindowsOptionalFeature -Online -FeatureName IIS-WindowsAuthentication
```

## Step 2: Build the Application

### 2.1 On Development Machine

1. Open PowerShell/Command Prompt
2. Navigate to the project directory
3. Build and publish the application:

```bash
dotnet publish -c Release -o ./publish
```

This will create a `publish` folder with all necessary files.

## Step 3: Deploy to Windows Server

### 3.1 Copy Files

1. Create a folder on the server (e.g., `C:\inetpub\FileGallery`)
2. Copy all files from the `publish` folder to `C:\inetpub\FileGallery`
3. Copy `web.config` to the root directory if not already there

### 3.2 Set Folder Permissions

1. Right-click on `C:\inetpub\FileGallery`
2. Select Properties → Security → Edit
3. Add `IIS_IUSRS` group with the following permissions:
   - Read & Execute
   - List folder contents
   - Read
   - Write (for uploads and database)
4. Click Apply

### 3.3 Create Upload Directories

Create these folders inside `C:\inetpub\FileGallery\wwwroot`:
```
wwwroot\
├── uploads\
│   ├── files\
│   └── anonymous\
```

Set Write permissions for `IIS_IUSRS` on these folders.

## Step 4: Configure IIS

### 4.1 Create Application Pool

1. Open **IIS Manager**
2. Right-click on **Application Pools** → **Add Application Pool**
3. Settings:
   - Name: `FileGalleryAppPool`
   - .NET CLR version: **No Managed Code**
   - Managed pipeline mode: **Integrated**
4. Click **OK**
5. Right-click the new pool → **Advanced Settings**
   - Set **Start Mode** to **AlwaysRunning**
   - Set **Identity** to **ApplicationPoolIdentity**

### 4.2 Create Website

1. In IIS Manager, right-click **Sites** → **Add Website**
2. Settings:
   - Site name: `FileGallery`
   - Application pool: Select `FileGalleryAppPool`
   - Physical path: `C:\inetpub\FileGallery`
   - Binding:
     - Type: **http**
     - Port: **80** (or your preferred port)
     - Host name: Leave blank or enter your domain
3. Click **OK**

### 4.3 Configure Authentication (Optional)

If you want to enable Windows Authentication:

1. Select your site in IIS Manager
2. Double-click **Authentication**
3. Enable **Windows Authentication**
4. Keep **Anonymous Authentication** enabled (the app controls when to require AD auth)

## Step 5: Configure the Application

### 5.1 Database Configuration

The application uses SQLite by default. The database file `FileGallery.db` will be created automatically in the application directory on first run.

No additional configuration needed for SQLite.

### 5.2 Alternative: Use SQL Server

If you prefer SQL Server instead of SQLite:

1. Edit `appsettings.json`:
```json
"ConnectionStrings": {
  "DefaultConnection": "Server=YOUR_SERVER;Database=FileGallery;Trusted_Connection=True;"
}
```

2. Edit `Program.cs`, replace:
```csharp
options.UseSqlite(builder.Configuration.GetConnectionString("DefaultConnection"))
```
with:
```csharp
options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection"))
```

3. Install SQL Server package:
```bash
dotnet add package Microsoft.EntityFrameworkCore.SqlServer
```

4. Rebuild and redeploy

## Step 6: First Run & Admin Access

### 6.1 Start the Application

1. In IIS Manager, select your site
2. Click **Browse** on the right panel
3. The application should launch in your browser

### 6.2 Access Admin Panel

The admin panel uses Windows Authentication:

1. Navigate to: `http://yourserver/Admin`
2. You'll be prompted for Windows credentials
3. Log in with a valid Windows account

**Important**: Any Windows authenticated user can access the admin panel. To restrict this:
- Use IIS URL Authorization rules
- Or modify the `AdminController` to check for specific AD groups

### 6.3 Configure Settings

1. Go to Admin → Settings
2. Configure:
   - **Windows AD Authentication**: Choose whether to require AD auth for all users
   - **Maximum Upload Size**: Set the max file size for anonymous uploads
   - **Allowed File Extensions**: Define which file types can be uploaded

## Step 7: Troubleshooting

### Common Issues

**Issue 1: 500 Internal Server Error**
- Check application logs in `C:\inetpub\FileGallery\logs`
- Ensure .NET 8.0 Hosting Bundle is installed
- Verify folder permissions for `IIS_IUSRS`

**Issue 2: Database not created**
- Ensure `IIS_IUSRS` has Write permissions on the application directory
- Check that SQLite DLLs are present in the deployment

**Issue 3: File upload fails**
- Verify `wwwroot\uploads` folder exists with Write permissions
- Check `web.config` has correct `maxAllowedContentLength`
- Ensure `MaxUploadSizeMB` in Settings is reasonable

**Issue 4: Windows Authentication not working**
- Verify Windows Authentication is enabled in IIS
- Check that the server is part of a domain (if requiring AD)
- Ensure IE/Edge users have the site in "Local intranet" zone

**Issue 5: Preview not working for Office files**
- Office previews use Microsoft's online viewer
- Ensure the server has internet access
- Files must be accessible via public URL for Office preview to work

### Enable Detailed Errors

For troubleshooting, edit `web.config`:

```xml
<environmentVariables>
  <environmentVariable name="ASPNETCORE_ENVIRONMENT" value="Development" />
</environmentVariables>
```

**Important**: Change back to "Production" after troubleshooting!

## Step 8: Security Considerations

1. **HTTPS**: Configure SSL certificate in IIS for production use
2. **Admin Access**: Restrict admin panel to specific AD groups
3. **File Validation**: The app validates file extensions, but consider additional scanning
4. **Database Backup**: Schedule regular backups of `FileGallery.db`
5. **Anonymous Uploads**: Monitor the anonymous upload folder regularly

## Step 9: Maintenance

### Backup Database
```bash
copy C:\inetpub\FileGallery\FileGallery.db C:\Backups\FileGallery_%date%.db
```

### Update Application
1. Stop the site in IIS
2. Replace files in `C:\inetpub\FileGallery`
3. Start the site

### Monitor Disk Space
Anonymous uploads can consume disk space. Regularly review and approve or delete files from the Admin panel.

## Support

For issues or questions, check:
- Application logs in `logs` folder
- IIS logs in `C:\inetpub\logs\LogFiles`
- Windows Event Viewer → Application logs

## Project Structure

```
FileGallery/
├── Controllers/
│   ├── HomeController.cs          # Public-facing file gallery
│   └── AdminController.cs         # Admin management
├── Models/
│   ├── Category.cs                # Category model
│   ├── FileItem.cs                # File model
│   └── AppSettings.cs             # Settings model
├── Data/
│   └── ApplicationDbContext.cs    # EF Core database context
├── Views/
│   ├── Home/
│   │   ├── Index.cshtml          # Main gallery view
│   │   └── Preview.cshtml        # File preview popup
│   ├── Admin/
│   │   ├── Index.cshtml          # Admin dashboard
│   │   ├── Categories.cshtml     # Category management
│   │   ├── Files.cshtml          # File management
│   │   ├── AnonymousUploads.cshtml # Anonymous uploads review
│   │   └── Settings.cshtml       # Application settings
│   └── Shared/
│       └── _Layout.cshtml        # Common layout
├── wwwroot/
│   └── uploads/                   # Upload storage
├── Program.cs                     # Application startup
├── appsettings.json              # Configuration
└── web.config                    # IIS configuration
```

---

**Deployment complete!** Your File Gallery is now running on IIS with Windows Server.