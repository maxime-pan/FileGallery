# Security Best Practices for File Gallery

## Authentication & Authorization

### 1. Restrict Admin Access to Specific AD Groups

By default, any authenticated Windows user can access the admin panel. To restrict to specific groups:

**Option A: Configure in web.config**

```xml
<location path="Admin">
  <system.webServer>
    <security>
      <authorization>
        <remove users="*" roles="" verbs="" />
        <add accessType="Allow" roles="DOMAIN\FileGalleryAdmins" />
        <add accessType="Deny" users="*" />
      </authorization>
    </security>
  </system.webServer>
</location>
```

**Option B: Add Authorization Policy in Program.cs**

```csharp
builder.Services.AddAuthorization(options =>
{
    options.AddPolicy("AdminOnly", policy =>
        policy.RequireRole("DOMAIN\\FileGalleryAdmins"));
});
```

Then update AdminController:
```csharp
[Authorize(Policy = "AdminOnly")]
public class AdminController : Controller
{
    // ...
}
```

### 2. Enable HTTPS

Generate and install SSL certificate in IIS:

```powershell
# Create self-signed certificate (for testing only)
New-SelfSignedCertificate -DnsName "filegallery.yourdomain.com" -CertStoreLocation "cert:\LocalMachine\My"

# For production, obtain a certificate from:
# - Let's Encrypt (free)
# - Your organization's CA
# - Commercial CA (DigiCert, GoDaddy, etc.)
```

Configure HTTPS redirect in `Program.cs`:
```csharp
app.UseHttpsRedirection();
app.UseHsts(); // Add HSTS for production
```

### 3. Implement Rate Limiting for Anonymous Uploads

Add rate limiting to prevent abuse:

```bash
dotnet add package AspNetCoreRateLimit
```

Update `Program.cs`:
```csharp
builder.Services.AddMemoryCache();
builder.Services.Configure<IpRateLimitOptions>(options =>
{
    options.GeneralRules = new List<RateLimitRule>
    {
        new RateLimitRule
        {
            Endpoint = "POST:/Home/AnonymousUpload",
            Limit = 10,
            Period = "1h"
        }
    };
});
builder.Services.AddInMemoryRateLimiting();
builder.Services.AddSingleton<IRateLimitConfiguration, RateLimitConfiguration>();
```

---

## File Upload Security

### 1. File Type Validation

The app already validates extensions, but add MIME type checking:

```csharp
// In HomeController.AnonymousUpload
private bool IsValidFileType(IFormFile file)
{
    var allowedMimeTypes = new[]
    {
        "application/pdf",
        "image/jpeg",
        "image/png",
        "image/gif",
        "application/msword",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    };
    
    return allowedMimeTypes.Contains(file.ContentType.ToLower());
}

// Usage
if (!IsValidFileType(file))
    return Json(new { success = false, message = "Invalid file type" });
```

### 2. Scan Uploaded Files for Malware

Integrate with Windows Defender or third-party antivirus:

```csharp
private async Task<bool> ScanFileForVirus(string filePath)
{
    try
    {
        // Use Windows Defender via PowerShell
        var process = new Process
        {
            StartInfo = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                Arguments = $"-Command \"Start-MpScan -ScanPath '{filePath}' -ScanType CustomScan\"",
                RedirectStandardOutput = true,
                UseShellExecute = false,
                CreateNoWindow = true
            }
        };
        
        process.Start();
        await process.WaitForExitAsync();
        
        return process.ExitCode == 0;
    }
    catch
    {
        // If scan fails, reject file for safety
        return false;
    }
}

// In upload method
if (!await ScanFileForVirus(filePath))
{
    System.IO.File.Delete(filePath);
    return Json(new { success = false, message = "File failed security scan" });
}
```

### 3. Prevent Path Traversal

Ensure filenames can't escape upload directory:

```csharp
private string SanitizeFileName(string fileName)
{
    // Remove any path characters
    fileName = Path.GetFileName(fileName);
    
    // Remove potentially dangerous characters
    var invalidChars = Path.GetInvalidFileNameChars();
    fileName = string.Join("_", fileName.Split(invalidChars));
    
    // Prevent hidden files
    fileName = fileName.TrimStart('.');
    
    // Limit length
    if (fileName.Length > 255)
        fileName = fileName.Substring(0, 255);
    
    return fileName;
}
```

### 4. Store Files Outside Web Root (Recommended)

Move uploads outside wwwroot for better security:

```csharp
// Update Program.cs to add file serving
var fileStoragePath = Path.Combine(builder.Environment.ContentRootPath, "FileStorage");
Directory.CreateDirectory(fileStoragePath);

// Add static file options for serving from outside wwwroot
app.UseStaticFiles(new StaticFileOptions
{
    FileProvider = new PhysicalFileProvider(fileStoragePath),
    RequestPath = "/secure-files",
    OnPrepareResponse = ctx =>
    {
        // Add security headers
        ctx.Context.Response.Headers.Add("X-Content-Type-Options", "nosniff");
        ctx.Context.Response.Headers.Add("X-Frame-Options", "DENY");
    }
});
```

---

## Database Security

### 1. Encrypt Database Connection String

Use User Secrets for development:
```bash
dotnet user-secrets init
dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Your-Connection-String"
```

For production, use:
- Windows Data Protection API (DPAPI)
- Azure Key Vault
- Environment variables with encryption

### 2. Implement SQL Injection Prevention

Entity Framework Core already protects against SQL injection. If writing raw SQL:

```csharp
// NEVER do this:
var query = $"SELECT * FROM FileItems WHERE FileName = '{userInput}'";

// Instead, use parameterized queries:
var query = _context.FileItems
    .FromSqlRaw("SELECT * FROM FileItems WHERE FileName = {0}", userInput)
    .ToList();
```

### 3. Database File Permissions

Restrict database file access:
```powershell
# Remove inheritance
icacls "C:\inetpub\FileGallery\FileGallery.db" /inheritance:r

# Grant only necessary permissions
icacls "C:\inetpub\FileGallery\FileGallery.db" /grant "IIS_IUSRS:(R,W)"
icacls "C:\inetpub\FileGallery\FileGallery.db" /grant "Administrators:(F)"
```

---

## Web Security Headers

Add security headers in `Program.cs`:

```csharp
app.Use(async (context, next) =>
{
    // Prevent clickjacking
    context.Response.Headers.Add("X-Frame-Options", "DENY");
    
    // Prevent MIME type sniffing
    context.Response.Headers.Add("X-Content-Type-Options", "nosniff");
    
    // Enable XSS protection
    context.Response.Headers.Add("X-XSS-Protection", "1; mode=block");
    
    // Content Security Policy
    context.Response.Headers.Add("Content-Security-Policy", 
        "default-src 'self'; " +
        "script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net https://code.jquery.com https://cdnjs.cloudflare.com; " +
        "style-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net https://cdnjs.cloudflare.com; " +
        "img-src 'self' data:; " +
        "font-src 'self' https://cdnjs.cloudflare.com;");
    
    // Referrer Policy
    context.Response.Headers.Add("Referrer-Policy", "strict-origin-when-cross-origin");
    
    // Permissions Policy
    context.Response.Headers.Add("Permissions-Policy", "geolocation=(), microphone=(), camera=()");
    
    await next();
});
```

---

## Logging and Monitoring

### 1. Enable Security Logging

Add logging to critical operations:

```csharp
private readonly ILogger<AdminController> _logger;

public async Task<IActionResult> DeleteFile(int id)
{
    var file = await _context.FileItems.FindAsync(id);
    if (file == null)
    {
        _logger.LogWarning("Attempt to delete non-existent file ID: {FileId} by user: {User}", 
            id, User.Identity.Name);
        return Json(new { success = false, message = "File not found" });
    }
    
    _logger.LogInformation("File deleted: {FileName} (ID: {FileId}) by user: {User}", 
        file.FileName, id, User.Identity.Name);
    
    // Delete file logic...
}
```

### 2. Monitor Failed Authentication Attempts

```csharp
app.Use(async (context, next) =>
{
    await next();
    
    if (context.Response.StatusCode == 401)
    {
        var logger = context.RequestServices.GetRequiredService<ILogger<Program>>();
        logger.LogWarning("Unauthorized access attempt to {Path} from {IP}", 
            context.Request.Path, 
            context.Connection.RemoteIpAddress);
    }
});
```

### 3. Audit Trail for Admin Actions

Create an audit log table:

```csharp
public class AuditLog
{
    public int AuditId { get; set; }
    public string UserName { get; set; }
    public string Action { get; set; }
    public string EntityType { get; set; }
    public string EntityId { get; set; }
    public DateTime Timestamp { get; set; }
    public string IpAddress { get; set; }
}

// Log actions
private async Task LogAudit(string action, string entityType, string entityId)
{
    var audit = new AuditLog
    {
        UserName = User.Identity.Name,
        Action = action,
        EntityType = entityType,
        EntityId = entityId,
        Timestamp = DateTime.Now,
        IpAddress = HttpContext.Connection.RemoteIpAddress?.ToString()
    };
    
    _context.AuditLogs.Add(audit);
    await _context.SaveChangesAsync();
}
```

---

## Regular Security Tasks

### Daily
- [ ] Review failed authentication logs
- [ ] Check for suspicious file uploads
- [ ] Monitor disk space usage

### Weekly
- [ ] Review audit logs for unusual admin activity
- [ ] Check for outdated anonymous uploads
- [ ] Verify backup completion

### Monthly
- [ ] Update NuGet packages: `dotnet outdated`
- [ ] Review and update allowed file extensions
- [ ] Test disaster recovery procedures
- [ ] Review user access permissions

### Quarterly
- [ ] Security patch updates
- [ ] SSL certificate renewal check
- [ ] Penetration testing (if applicable)
- [ ] Access control audit

---

## Incident Response Plan

If security breach detected:

1. **Immediate Actions**
   - Stop the IIS site
   - Disconnect from network if severe
   - Preserve logs

2. **Investigation**
   - Review access logs
   - Check file integrity
   - Identify compromised accounts

3. **Recovery**
   - Restore from clean backup
   - Reset compromised passwords
   - Patch vulnerabilities

4. **Post-Incident**
   - Document lessons learned
   - Update security policies
   - Improve monitoring

---

## Security Checklist

### Pre-Deployment
- [ ] HTTPS enabled with valid certificate
- [ ] Windows Authentication configured correctly
- [ ] Admin access restricted to authorized groups
- [ ] File upload size limits set appropriately
- [ ] Only necessary file types allowed
- [ ] Database permissions restricted
- [ ] Security headers configured
- [ ] Error handling doesn't expose sensitive info
- [ ] Logging enabled for security events

### Post-Deployment
- [ ] Change default admin passwords (if any)
- [ ] Test authentication and authorization
- [ ] Verify file uploads work but are restricted
- [ ] Check logs are being written
- [ ] Confirm backups are working
- [ ] Scan application with security tools
- [ ] Document security configuration

### Ongoing
- [ ] Regular security updates
- [ ] Monitor logs for anomalies
- [ ] Periodic access reviews
- [ ] Backup testing
- [ ] Security awareness training for admins

---

## Additional Resources

- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [ASP.NET Core Security](https://docs.microsoft.com/en-us/aspnet/core/security/)
- [Microsoft Security Response Center](https://msrc.microsoft.com/)

---

**Remember**: Security is an ongoing process, not a one-time setup. Regular monitoring and updates are essential.