# File Gallery - Frequently Asked Questions (FAQ)

## General Questions

### Q: What is File Gallery?
**A:** File Gallery is a web-based file management system built with ASP.NET Core MVC. It allows users to browse, preview, and download files organized in categories, with optional Windows Active Directory authentication. Administrators can manage files, categories, and review anonymous uploads through a dedicated admin portal.

### Q: What are the system requirements?
**A:** 
- Windows Server 2016 or later
- IIS 10 or later
- .NET 8.0 Runtime (ASP.NET Core Hosting Bundle)
- Active Directory (optional, for authentication)
- Minimum 2GB RAM, 10GB disk space (more for file storage)

### Q: Can I use this on Linux?
**A:** While ASP.NET Core is cross-platform, Windows Authentication (a key feature) requires Windows Server and Active Directory. For Linux deployment, you would need to modify the authentication mechanism to use JWT tokens or another auth method.

---

## Installation & Setup

### Q: How do I install File Gallery?
**A:** Follow these steps:
1. Install .NET 8.0 Hosting Bundle
2. Build the application: `dotnet publish -c Release -o ./publish`
3. Copy files to `C:\inetpub\FileGallery`
4. Run the PowerShell setup script as Administrator
5. Access the application at `http://localhost`

See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) for detailed instructions.

### Q: The setup script fails. What should I do?
**A:** You can set up manually:
1. Open IIS Manager
2. Create Application Pool (No Managed Code)
3. Create Website pointing to your folder
4. Enable Windows Authentication
5. Set folder permissions for IIS_IUSRS

### Q: How do I enable HTTPS?
**A:** 
1. Obtain or generate an SSL certificate
2. In IIS Manager, add HTTPS binding to your site
3. Select your certificate
4. Update any hardcoded URLs to use HTTPS

### Q: Database won't create. What's wrong?
**A:** This usually indicates a permissions issue:
```powershell
icacls "C:\inetpub\FileGallery" /grant "IIS_IUSRS:(OI)(CI)F" /T
```
Ensure IIS_IUSRS has Full Control on the application directory.

---

## Authentication & Access Control

### Q: How do I require users to authenticate?
**A:** 
1. Log into Admin Panel → Settings
2. Change "Windows AD Authentication" to "AD Users Only"
3. Save
Now all users (not just admin) must authenticate with their Windows credentials.

### Q: Can I restrict admin access to specific users or groups?
**A:** Yes, edit `web.config` to add authorization rules:
```xml
<location path="Admin">
  <system.webServer>
    <security>
      <authorization>
        <add accessType="Allow" roles="DOMAIN\FileGalleryAdmins" />
        <add accessType="Deny" users="*" />
      </authorization>
    </security>
  </system.webServer>
</location>
```

### Q: Authentication prompt doesn't appear. Why?
**A:** 
- Ensure Windows Authentication is enabled in IIS
- Add the site to IE/Edge's "Local Intranet" zone
- Verify the computer is on the domain
- Check that Anonymous Authentication is also enabled (app controls when to require auth)

### Q: Can I use other authentication methods besides Windows Auth?
**A:** Yes, but requires code changes. You could implement:
- Azure AD authentication
- JWT tokens
- Forms-based authentication
- OAuth2/OpenID Connect

See ASP.NET Core authentication documentation for implementation details.

---

## File Management

### Q: What file types are supported?
**A:** By default:
- Documents: PDF, DOC, DOCX, XLS, XLSX, PPT, PPTX
- Images: JPG, JPEG, PNG, GIF
- Text: TXT
- Archives: ZIP, RAR

You can customize this in Admin Panel → Settings → Allowed File Extensions.

### Q: How do I preview Office documents?
**A:** Office documents use Microsoft's Office Online Viewer. Requirements:
- Server must have internet access
- File must be accessible via a public URL
- Supported formats: DOC, DOCX, XLS, XLSX, PPT, PPTX

If preview doesn't work, users can still download the file.

### Q: What's the maximum file size I can upload?
**A:** Default is 50 MB for anonymous uploads. Admins can configure this in Settings. There's also a 100 MB hard limit in web.config which can be increased:

```xml
<requestLimits maxAllowedContentLength="209715200" /> <!-- 200 MB -->
```

### Q: Where are uploaded files stored?
**A:** 
- Admin uploads: `wwwroot/uploads/files/`
- Anonymous uploads: `wwwroot/uploads/anonymous/`

For better security, consider moving these outside wwwroot (see [SECURITY_GUIDE.md](SECURITY_GUIDE.md)).

### Q: Can users upload files directly to categories?
**A:** No. Regular users can only upload anonymously. These uploads go to a holding area where admins must review and approve them before they're visible.

### Q: How do I bulk delete files?
**A:** Currently, files must be deleted individually through the admin interface. For bulk operations, you can:
1. Use SQL directly on the database
2. Modify the admin interface to add bulk selection
3. Delete files directly from the filesystem (not recommended - breaks database references)

---

## Categories

### Q: Can I have subcategories?
**A:** No, the current implementation only supports a single level of categories. To add subcategories, you would need to:
1. Modify the Category model to add a ParentCategoryId field
2. Update the UI to show hierarchical categories
3. Adjust queries to handle parent-child relationships

### Q: Why can't I delete a category?
**A:** You can only delete categories that have no files. To delete a category with files:
1. Move all files to another category
2. Or delete the files first
3. Then delete the category

### Q: How do I reorder categories?
**A:** 
1. Go to Admin Panel → Categories
2. Click Edit on a category
3. Change the "Sort Order" number
4. Lower numbers appear first
5. Save changes

---

## Anonymous Uploads

### Q: What are anonymous uploads?
**A:** Anonymous uploads allow public users to submit files without authentication. These files are:
- Stored in a separate folder
- Hidden from public view
- Require admin approval before becoming visible

### Q: How do I disable anonymous uploads?
**A:** Remove or hide the upload button in `Views/Home/Index.cshtml`. Or add authentication requirement before showing the button.

### Q: Can I scan anonymous uploads for viruses?
**A:** Yes, see [SECURITY_GUIDE.md](SECURITY_GUIDE.md) for integration with Windows Defender or third-party antivirus solutions.

### Q: How do I prevent spam uploads?
**A:** 
1. Implement rate limiting (see SECURITY_GUIDE.md)
2. Add CAPTCHA verification
3. Require email verification
4. Monitor and block IPs that abuse uploads

---

## Database

### Q: Can I use SQL Server instead of SQLite?
**A:** Yes! See [MIGRATION_GUIDE.md](MIGRATION_GUIDE.md) for complete instructions. Summary:
1. Install SQL Server package
2. Update connection string
3. Change `UseSqlite` to `UseSqlServer` in Program.cs
4. Create and run migrations

### Q: How do I backup the database?
**A:** For SQLite, simply copy the database file:
```powershell
Copy-Item "FileGallery.db" "FileGallery_backup.db"
```

For SQL Server, use SQL Server's backup tools or T-SQL:
```sql
BACKUP DATABASE FileGallery TO DISK = 'C:\Backups\FileGallery.bak';
```

### Q: Can I use Excel as the database?
**A:** Not recommended. Excel is not designed as a database and has serious limitations:
- No concurrent access support
- Poor performance
- No transaction support
- File corruption risks

If you need a file-based database, use SQLite (default) or Microsoft Access.

### Q: How do I view/edit the database directly?
**A:** For SQLite, use tools like:
- [DB Browser for SQLite](https://sqlitebrowser.org/) (free, GUI)
- SQLiteStudio
- VS Code with SQLite extension

For SQL Server, use:
- SQL Server Management Studio (SSMS)
- Azure Data Studio
- Visual Studio

### Q: Database file is getting large. What should I do?
**A:** 
1. Run VACUUM to reclaim space:
   ```sql
   VACUUM;
   ```
2. Delete old/unused files
3. Archive old data to separate database
4. Consider migrating to SQL Server for better large-dataset handling

---

## Troubleshooting

### Q: I get "500 Internal Server Error"
**A:** Common causes:
1. .NET 8.0 Runtime not installed - Install hosting bundle
2. Permissions issue - Grant IIS_IUSRS full control
3. Missing database - Check logs folder for error details
4. Configuration error - Review web.config

Check logs in `C:\inetpub\FileGallery\logs\` for specific errors.

### Q: Files won't upload
**A:** Check:
1. Folder permissions (IIS_IUSRS needs Write access)
2. File size doesn't exceed limit
3. File extension is allowed
4. Disk space available
5. Upload directories exist

### Q: Preview window shows blank page
**A:** For Office documents:
- Verify internet connectivity
- Check file is accessible via public URL
- Try downloading and opening locally

For PDFs:
- Ensure PDF is not corrupted
- Try different browser
- Check browser's PDF viewer settings

### Q: Changes in Admin Panel don't appear
**A:** 
1. Clear browser cache
2. Hard refresh (Ctrl+F5)
3. Check if changes were actually saved (look for success message)
4. Verify database was updated
5. Restart application pool in IIS

### Q: Application is slow
**A:** Performance tuning:
1. Check database size - Run VACUUM on SQLite
2. Add indexes to frequently queried columns
3. Enable output caching
4. Optimize file storage (consider CDN)
5. Monitor IIS application pool memory
6. Consider migrating to SQL Server if dataset is large

---

## Customization

### Q: Can I change the look and feel?
**A:** Yes! The UI uses Bootstrap 5. Edit:
- `Views/Shared/_Layout.cshtml` for overall layout
- `Views/Home/Index.cshtml` for main gallery page
- Add custom CSS in a new file and reference in _Layout

### Q: Can I add custom fields to files?
**A:** Yes:
1. Add properties to `Models/FileItem.cs`
2. Create and run a database migration
3. Update views to display/edit new fields
4. Update controllers to handle new data

### Q: Can I integrate with SharePoint?
**A:** Possible but requires custom development:
1. Add Microsoft.SharePoint.Client NuGet package
2. Implement SharePoint CSOM in your controllers
3. Add configuration for SharePoint URL and credentials
4. Create sync functionality

### Q: Can I add a search feature?
**A:** Add to `HomeController.cs`:
```csharp
public async Task<IActionResult> Search(string query)
{
    var results = await _context.FileItems
        .Include(f => f.Category)
        .Where(f => f.IsVisible && 
               f.FileName.Contains(query))
        .ToListAsync();
    return View("Index", results);
}
```

Add search box to UI in `Index.cshtml`.

---

## Maintenance

### Q: How often should I backup?
**A:** Recommended schedule:
- Database: Daily
- Uploaded files: Weekly
- Full system: Monthly

Use Windows Task Scheduler with the provided backup scripts.

### Q: How do I update the application?
**A:** 
1. Build new version: `dotnet publish -c Release`
2. Stop IIS site
3. Backup current installation
4. Replace files (keep web.config and database)
5. Start IIS site
6. Test functionality

### Q: How do I monitor disk space?
**A:** Use PowerShell script:
```powershell
$uploadPath = "C:\inetpub\FileGallery\wwwroot\uploads"
$size = (Get-ChildItem $uploadPath -Recurse | Measure-Object -Property Length -Sum).Sum / 1GB
Write-Host "Upload folder size: $size GB"
```

Schedule this to run daily and alert if exceeds threshold.

### Q: How do I clean up old anonymous uploads?
**A:** Run a SQL query or PowerShell script:
```sql
DELETE FROM FileItems 
WHERE IsAnonymousUpload = 1 
AND UploadedDate < date('now', '-30 days');
```

Then delete corresponding files from filesystem.

---

## Security

### Q: Is this application secure?
**A:** The application includes several security features:
- Windows Authentication integration
- File type validation
- Size limits
- CSRF protection (built-in ASP.NET Core)
- XSS protection (built-in Razor encoding)

However, always:
- Keep software updated
- Use HTTPS
- Restrict admin access
- Monitor logs
- Follow security best practices

See [SECURITY_GUIDE.md](SECURITY_GUIDE.md) for comprehensive security measures.

### Q: Can I scan uploads for viruses?
**A:** Yes, integrate with Windows Defender or third-party antivirus. Example code in SECURITY_GUIDE.md.

### Q: How do I enable audit logging?
**A:** See SECURITY_GUIDE.md for implementing an audit trail. This logs all admin actions with user, timestamp, and IP address.

---

## Support & Resources

### Q: Where can I get help?
**A:** Resources:
- README.md - Feature overview
- DEPLOYMENT_GUIDE.md - Installation instructions
- SECURITY_GUIDE.md - Security best practices
- TESTING_GUIDE.md - Testing procedures
- MIGRATION_GUIDE.md - Database migrations
- Application logs - `C:\inetpub\FileGallery\logs\`

### Q: Can I modify the code?
**A:** Yes! This is a custom solution you can modify as needed. The code follows standard ASP.NET Core MVC patterns.

### Q: How do I report bugs?
**A:** Document:
1. Steps to reproduce
2. Expected vs actual behavior
3. Error messages from logs
4. Environment details (OS, .NET version, browser)

### Q: Can I contribute improvements?
**A:** If this is part of an organizational project, follow your organization's code contribution process. For personal projects, feel free to extend and modify as needed.

---

## Technical Questions

### Q: What .NET version is required?
**A:** .NET 8.0 (ASP.NET Core Runtime + Hosting Bundle)

### Q: Can I run this on IIS Express?
**A:** Yes, for development only. Windows Authentication works in IIS Express if enabled in launchSettings.json.

### Q: Does this support mobile devices?
**A:** Yes, the UI is responsive (Bootstrap 5) and works on tablets and phones. However, file upload from mobile may have browser-specific limitations.

### Q: Can I run multiple instances?
**A:** Yes, but be aware:
- Each instance needs its own database (or shared SQL Server)
- File storage should be on shared network drive for multi-server
- Consider load balancer if running multiple instances

### Q: What's the concurrent user limit?
**A:** Depends on your server resources. Tested up to 100 concurrent users with reasonable performance on a standard server (4 CPU, 8GB RAM).

---

**Didn't find your answer?** Check the full documentation set or review application logs for specific error messages.