# Testing Guide for File Gallery

## Manual Testing Checklist

### Public Site Testing

#### Category Navigation
- [ ] Click "All Files" - displays all visible files
- [ ] Click each category - filters files correctly
- [ ] Verify active categories appear in sidebar
- [ ] Verify inactive categories are hidden
- [ ] Check category sort order is correct

#### File Browsing
- [ ] Files display with correct information (name, size, date, category)
- [ ] File extensions show as badges
- [ ] Files are sorted alphabetically by name
- [ ] No anonymous upload files appear in public view
- [ ] Hidden files don't appear

#### File Preview
- [ ] Click file - opens popup window
- [ ] PDF preview works correctly
- [ ] Image preview displays properly (JPG, PNG, GIF)
- [ ] Office document preview works (requires internet)
- [ ] Text file preview shows content
- [ ] Unsupported files show download-only message
- [ ] Download button works in preview
- [ ] Preview window closes properly

#### Anonymous Upload
- [ ] Upload button visible in bottom-right corner
- [ ] Upload modal opens on click
- [ ] File selection works
- [ ] Valid file uploads successfully
- [ ] Oversized file rejected with message
- [ ] Invalid extension rejected with message
- [ ] Success message appears after upload
- [ ] Modal closes after successful upload
- [ ] Uploaded file NOT visible in public view

### Admin Panel Testing

#### Authentication
- [ ] /Admin requires Windows authentication
- [ ] Unauthenticated users redirected to login
- [ ] Authenticated domain users can access
- [ ] User identity displays in navbar

#### Dashboard
- [ ] Total categories count is correct
- [ ] Total files count is correct
- [ ] Anonymous uploads count is correct
- [ ] Navigation menu works properly

#### Category Management
- [ ] List shows all categories
- [ ] Create new category works
- [ ] Edit existing category works
- [ ] Toggle active/inactive status works
- [ ] Change sort order reflects in public view
- [ ] Delete category works (if no files)
- [ ] Delete category blocked (if has files)
- [ ] Changes appear immediately after save

#### File Management
- [ ] List shows all non-anonymous files
- [ ] Upload file to category works
- [ ] Multiple files upload correctly
- [ ] Toggle visibility works (eye icon)
- [ ] Visibility changes immediately
- [ ] Delete file works
- [ ] File physically deleted from disk
- [ ] Database record removed

#### Anonymous Uploads Management
- [ ] List shows all anonymous uploads
- [ ] Download anonymous file works
- [ ] Approve file moves to category
- [ ] Approved file appears in public view
- [ ] Delete anonymous file works
- [ ] List updates after approval/deletion

#### Settings
- [ ] AD Authentication toggle works
  - Set to "AD Users Only" - public site requires auth
  - Set to "Public Access" - public site open
- [ ] Max upload size changes take effect
- [ ] Allowed extensions changes take effect
- [ ] Upload respects new size limit
- [ ] Upload respects new extension list
- [ ] Success message appears after save

### Windows Authentication Testing

#### Public Access Mode
- [ ] Anonymous users can browse files
- [ ] Anonymous users can upload files
- [ ] Public site accessible without login
- [ ] Admin panel still requires auth

#### AD Users Only Mode
- [ ] Public site requires Windows authentication
- [ ] Challenge prompt appears for non-authenticated
- [ ] Domain users can access after login
- [ ] Non-domain users cannot access

### Edge Cases & Error Handling

#### File Operations
- [ ] Upload file with special characters in name
- [ ] Upload file with very long name (255+ chars)
- [ ] Upload 0-byte file
- [ ] Upload maximum size file
- [ ] Upload file while category is being deleted
- [ ] Preview deleted file (should 404)
- [ ] Download deleted file (should 404)

#### Category Operations
- [ ] Create category with duplicate name
- [ ] Delete last remaining category
- [ ] Deactivate all categories
- [ ] Change sort order to negative numbers
- [ ] Change sort order to very large numbers

#### Database Operations
- [ ] App starts with no database (creates new)
- [ ] App starts with corrupted database
- [ ] Concurrent file uploads
- [ ] Simultaneous admin actions

#### Network & Performance
- [ ] Slow upload (large file)
- [ ] Upload interrupted mid-transfer
- [ ] Multiple concurrent users
- [ ] Office preview with no internet

---

## Automated Testing Setup

### Unit Tests

Create `FileGallery.Tests` project:

```bash
dotnet new xunit -n FileGallery.Tests
cd FileGallery.Tests
dotnet add reference ../FileGallery/FileGallery.csproj
dotnet add package Microsoft.EntityFrameworkCore.InMemory
dotnet add package Moq
```

#### Example Test: Category Creation

```csharp
using Xunit;
using Microsoft.EntityFrameworkCore;
using FileGallery.Data;
using FileGallery.Models;
using FileGallery.Controllers;
using Microsoft.AspNetCore.Mvc;

public class CategoryTests
{
    private ApplicationDbContext GetInMemoryContext()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .Options;
        
        return new ApplicationDbContext(options);
    }
    
    [Fact]
    public async Task CreateCategory_ValidData_ReturnsSuccess()
    {
        // Arrange
        var context = GetInMemoryContext();
        var controller = new AdminController(context, null);
        var category = new Category
        {
            Name = "Test Category",
            Description = "Test Description",
            SortOrder = 1,
            IsActive = true
        };
        
        // Act
        var result = await controller.CreateCategory(category);
        
        // Assert
        var jsonResult = Assert.IsType<JsonResult>(result);
        dynamic value = jsonResult.Value;
        Assert.True(value.success);
        
        var saved = await context.Categories.FirstOrDefaultAsync(c => c.Name == "Test Category");
        Assert.NotNull(saved);
    }
    
    [Fact]
    public async Task DeleteCategory_WithFiles_ReturnsFail()
    {
        // Arrange
        var context = GetInMemoryContext();
        var category = new Category { CategoryId = 1, Name = "Test", IsActive = true };
        var file = new FileItem { CategoryId = 1, FileName = "test.pdf", IsVisible = true };
        
        context.Categories.Add(category);
        context.FileItems.Add(file);
        await context.SaveChangesAsync();
        
        var controller = new AdminController(context, null);
        
        // Act
        var result = await controller.DeleteCategory(1);
        
        // Assert
        var jsonResult = Assert.IsType<JsonResult>(result);
        dynamic value = jsonResult.Value;
        Assert.False(value.success);
        Assert.Equal("Cannot delete category with files", value.message);
    }
}
```

#### Example Test: File Upload Validation

```csharp
public class FileUploadTests
{
    [Theory]
    [InlineData(".pdf", true)]
    [InlineData(".exe", false)]
    [InlineData(".jpg", true)]
    [InlineData(".bat", false)]
    public void ValidateFileExtension_ReturnsExpectedResult(string extension, bool expected)
    {
        // Arrange
        var allowedExtensions = new[] { ".pdf", ".jpg", ".png", ".doc", ".docx" };
        
        // Act
        var result = allowedExtensions.Contains(extension.ToLower());
        
        // Assert
        Assert.Equal(expected, result);
    }
    
    [Fact]
    public void ValidateFileSize_ExceedsLimit_ReturnsFalse()
    {
        // Arrange
        long fileSize = 60 * 1024 * 1024; // 60 MB
        int maxSizeMB = 50;
        
        // Act
        bool isValid = fileSize <= (maxSizeMB * 1024 * 1024);
        
        // Assert
        Assert.False(isValid);
    }
}
```

### Integration Tests

```csharp
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

public class IntegrationTests : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly WebApplicationFactory<Program> _factory;
    
    public IntegrationTests(WebApplicationFactory<Program> factory)
    {
        _factory = factory;
    }
    
    [Fact]
    public async Task HomePage_ReturnsSuccess()
    {
        // Arrange
        var client = _factory.CreateClient();
        
        // Act
        var response = await client.GetAsync("/");
        
        // Assert
        response.EnsureSuccessStatusCode();
        Assert.Equal("text/html; charset=utf-8", 
            response.Content.Headers.ContentType.ToString());
    }
    
    [Fact]
    public async Task AdminPanel_RequiresAuthentication()
    {
        // Arrange
        var client = _factory.CreateClient(new WebApplicationFactoryClientOptions
        {
            AllowAutoRedirect = false
        });
        
        // Act
        var response = await client.GetAsync("/Admin");
        
        // Assert
        Assert.Equal(System.Net.HttpStatusCode.Unauthorized, response.StatusCode);
    }
}
```

---

## Performance Testing

### Load Testing with Apache Bench

Test concurrent users:

```bash
# Install Apache Bench (comes with Apache HTTP Server)

# Test homepage - 1000 requests, 10 concurrent
ab -n 1000 -c 10 http://localhost/

# Test file download
ab -n 100 -c 5 http://localhost/Home/Download/1

# Test upload endpoint (requires auth)
ab -n 50 -c 5 -p upload.txt -T application/json http://localhost/Home/AnonymousUpload
```

### Stress Testing with PowerShell

```powershell
# Test concurrent file uploads
$jobs = @()
1..10 | ForEach-Object {
    $jobs += Start-Job -ScriptBlock {
        $file = Get-Item "C:\TestFiles\sample.pdf"
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
        $base64 = [System.Convert]::ToBase64String($bytes)
        
        Invoke-WebRequest -Uri "http://localhost/Home/AnonymousUpload" `
            -Method POST `
            -Form @{ file = $file }
    }
}

Wait-Job $jobs
$jobs | Receive-Job
```

### Database Performance

```csharp
// Test large dataset
for (int i = 0; i < 10000; i++)
{
    var file = new FileItem
    {
        FileName = $"TestFile{i}.pdf",
        FilePath = $"test/path{i}.pdf",
        FileExtension = ".pdf",
        FileSize = 1024000,
        CategoryId = 1,
        IsVisible = true,
        UploadedDate = DateTime.Now
    };
    _context.FileItems.Add(file);
}
await _context.SaveChangesAsync();

// Measure query time
var sw = Stopwatch.StartNew();
var files = await _context.FileItems
    .Include(f => f.Category)
    .Where(f => f.IsVisible)
    .OrderBy(f => f.FileName)
    .ToListAsync();
sw.Stop();

Console.WriteLine($"Query time for {files.Count} files: {sw.ElapsedMilliseconds}ms");
```

---

## Security Testing

### Penetration Testing Checklist

#### Authentication Bypass
- [ ] Try accessing /Admin without authentication
- [ ] Try accessing admin endpoints directly
- [ ] Test with expired Windows credentials
- [ ] Test with non-domain credentials

#### File Upload Security
- [ ] Upload executable files (.exe, .bat, .ps1)
- [ ] Upload PHP/ASP scripts
- [ ] Upload files with double extensions (file.pdf.exe)
- [ ] Upload files with null bytes in name
- [ ] Upload extremely large files
- [ ] Upload files with XSS in filename

#### SQL Injection
- [ ] Enter `' OR '1'='1` in search/filter
- [ ] Try SQL commands in file names
- [ ] Test category names with SQL keywords

#### Path Traversal
- [ ] Upload file named `../../etc/passwd`
- [ ] Try accessing `../FileGallery.db`
- [ ] Request `/Home/Download/../../../web.config`

#### XSS Testing
- [ ] File name: `<script>alert('xss')</script>`
- [ ] Category name: `<img src=x onerror=alert(1)>`
- [ ] File description: `<iframe src="javascript:alert('xss')">`

### Tools for Security Testing

```bash
# OWASP ZAP (Zed Attack Proxy)
# Download from https://www.zaproxy.org/

# Nikto web scanner
nikto -h http://localhost

# SQLMap for SQL injection testing
sqlmap -u "http://localhost/?categoryId=1" --batch

# Nmap for port scanning
nmap -sV localhost
```

---

## User Acceptance Testing (UAT)

### UAT Test Cases

#### End User Scenarios

**Test Case 1: Browse and Download File**
1. User opens application
2. User sees list of categories
3. User clicks on "Documents" category
4. User sees filtered list of files
5. User clicks on "Report.pdf"
6. Preview window opens showing PDF
7. User clicks Download button
8. File downloads to user's computer
**Expected**: All steps complete without errors

**Test Case 2: Anonymous Upload**
1. User clicks upload button (bottom-right)
2. Upload modal appears
3. User selects a valid file
4. User clicks Upload
5. Success message appears
6. Modal closes
**Expected**: File uploaded successfully, not visible in public view

#### Admin Scenarios

**Test Case 3: Add New Category and File**
1. Admin logs into /Admin
2. Admin navigates to Categories
3. Admin clicks "Add Category"
4. Admin enters name "Projects"
5. Admin sets sort order to 3
6. Admin clicks Add
7. Category appears in list
8. Admin navigates to Files
9. Admin clicks "Upload File"
10. Admin selects category "Projects"
11. Admin selects a file
12. Admin clicks Upload
13. Admin returns to public site
14. File appears under Projects category
**Expected**: New category and file visible to public users

**Test Case 4: Review Anonymous Upload**
1. Public user uploads file anonymously
2. Admin navigates to Anonymous Uploads
3. Admin sees the uploaded file
4. Admin clicks Download to review
5. Admin clicks Approve
6. Admin selects "General" category
7. Admin clicks Approve button
8. File disappears from anonymous list
9. Admin navigates to public site
10. File visible under General category
**Expected**: Anonymous upload approved and published

---

## Test Data Preparation

### Sample Files for Testing

Create a folder `TestFiles` with:
- `sample.pdf` (5 MB PDF)
- `large.pdf` (50 MB PDF - test max size)
- `image.jpg` (2 MB image)
- `document.docx` (1 MB Word doc)
- `spreadsheet.xlsx` (500 KB Excel)
- `malicious.exe` (should be rejected)
- `script.ps1` (should be rejected)

### Database Seed Data

```sql
-- Insert test categories
INSERT INTO Categories (CategoryId, Name, Description, SortOrder, IsActive, CreatedDate)
VALUES 
(2, 'Documents', 'Official documents', 1, 1, datetime('now')),
(3, 'Reports', 'Annual reports', 2, 1, datetime('now')),
(4, 'Archived', 'Old files', 99, 0, datetime('now'));

-- Insert test files
INSERT INTO FileItems (FileName, FilePath, FileExtension, FileSize, CategoryId, IsVisible, IsAnonymousUpload, UploadedDate, UploadedBy)
VALUES
('Annual_Report_2023.pdf', 'uploads/files/report.pdf', '.pdf', 5242880, 3, 1, 0, datetime('now'), 'admin'),
('Company_Logo.png', 'uploads/files/logo.png', '.png', 102400, 2, 1, 0, datetime('now'), 'admin'),
('Hidden_File.txt', 'uploads/files/hidden.txt', '.txt', 1024, 2, 0, 0, datetime('now'), 'admin');
```

---

## Regression Testing

After any code changes, verify:

- [ ] All existing files still accessible
- [ ] All existing categories still work
- [ ] Authentication still functions
- [ ] File uploads still work
- [ ] Settings still save correctly
- [ ] Admin panel still accessible
- [ ] No new errors in logs

---

## Browser Compatibility Testing

Test on:
- [ ] Microsoft Edge (latest)
- [ ] Google Chrome (latest)
- [ ] Mozilla Firefox (latest)
- [ ] Safari (if Mac available)

Check:
- [ ] Layout renders correctly
- [ ] JavaScript functions work
- [ ] File uploads work
- [ ] File previews work
- [ ] Windows Auth prompts correctly

---

## Test Reporting Template

```markdown
## Test Execution Report

**Date**: YYYY-MM-DD
**Tester**: [Name]
**Environment**: [Dev/Test/Prod]
**Build Version**: [Version]

### Test Summary
- Total Tests: 50
- Passed: 48
- Failed: 2
- Blocked: 0

### Failed Tests
1. **Test Case**: Upload 100MB file
   **Expected**: File rejected with error message
   **Actual**: Application timeout
   **Severity**: Medium
   **Action**: Increase timeout, improve error handling

2. **Test Case**: Office file preview
   **Expected**: Document preview displays
   **Actual**: Blank screen
   **Severity**: Low
   **Action**: Check internet connectivity, update Office viewer URL

### Notes
- Anonymous upload rate limiting working correctly
- Performance acceptable up to 100 concurrent users
- All security tests passed

### Recommendations
- Add progress indicator for large uploads
- Improve error messages for users
- Consider compression for uploaded files
```

---

This comprehensive testing guide ensures your File Gallery application is reliable, secure, and user-friendly before deployment.