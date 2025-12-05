# Database Migration Guide

## SQLite to SQL Server Migration

If you need to migrate from SQLite to SQL Server after initial deployment:

### Step 1: Install SQL Server Package

Add the SQL Server NuGet package to your project:

```bash
dotnet add package Microsoft.EntityFrameworkCore.SqlServer
```

### Step 2: Update Connection String

Edit `appsettings.json`:

```json
{
  "ConnectionStrings": {
    "DefaultConnection": "Server=YOUR_SQL_SERVER;Database=FileGallery;Trusted_Connection=True;TrustServerCertificate=True;"
  }
}
```

For SQL Server with username/password:
```json
"DefaultConnection": "Server=YOUR_SQL_SERVER;Database=FileGallery;User Id=YOUR_USER;Password=YOUR_PASSWORD;TrustServerCertificate=True;"
```

### Step 3: Update Program.cs

Replace this line in `Program.cs`:

```csharp
options.UseSqlite(builder.Configuration.GetConnectionString("DefaultConnection"))
```

With:

```csharp
options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection"))
```

### Step 4: Create Database Migration

If you want to use EF Core Migrations (recommended):

1. Install EF Core tools globally:
```bash
dotnet tool install --global dotnet-ef
```

2. Add initial migration:
```bash
dotnet ef migrations add InitialCreate
```

3. Update database:
```bash
dotnet ef database update
```

### Step 5: Export Data from SQLite

Create a PowerShell script to export data:

```powershell
# Export-SqliteData.ps1
$sqliteDb = "FileGallery.db"
$outputFile = "data_export.sql"

# Install SQLite if needed
# Install-Module -Name PSSQLite

# Export Categories
$categories = Invoke-SqliteQuery -DataSource $sqliteDb -Query "SELECT * FROM Categories"
$categories | Export-Csv -Path "categories.csv" -NoTypeInformation

# Export FileItems
$files = Invoke-SqliteQuery -DataSource $sqliteDb -Query "SELECT * FROM FileItems"
$files | Export-Csv -Path "files.csv" -NoTypeInformation

# Export AppSettings
$settings = Invoke-SqliteQuery -DataSource $sqliteDb -Query "SELECT * FROM AppSettings"
$settings | Export-Csv -Path "settings.csv" -NoTypeInformation

Write-Host "Data exported successfully!" -ForegroundColor Green
```

### Step 6: Import Data to SQL Server

Create a C# console app or use SQL scripts:

```csharp
// Simple data migration tool
using Microsoft.Data.Sqlite;
using Microsoft.Data.SqlClient;

// Read from SQLite
using var sqliteConn = new SqliteConnection("Data Source=FileGallery.db");
sqliteConn.Open();

// Write to SQL Server
using var sqlConn = new SqlConnection("Server=YOUR_SERVER;Database=FileGallery;Trusted_Connection=True;");
sqlConn.Open();

// Migrate Categories
var cmd = new SqliteCommand("SELECT * FROM Categories", sqliteConn);
using var reader = cmd.ExecuteReader();
while (reader.Read())
{
    var insertCmd = new SqlCommand(
        "INSERT INTO Categories (CategoryId, Name, Description, SortOrder, IsActive, CreatedDate) " +
        "VALUES (@id, @name, @desc, @sort, @active, @created)", sqlConn);
    
    insertCmd.Parameters.AddWithValue("@id", reader["CategoryId"]);
    insertCmd.Parameters.AddWithValue("@name", reader["Name"]);
    insertCmd.Parameters.AddWithValue("@desc", reader["Description"]);
    insertCmd.Parameters.AddWithValue("@sort", reader["SortOrder"]);
    insertCmd.Parameters.AddWithValue("@active", reader["IsActive"]);
    insertCmd.Parameters.AddWithValue("@created", reader["CreatedDate"]);
    
    insertCmd.ExecuteNonQuery();
}

// Repeat for FileItems and AppSettings
```

---

## Using Excel as Database (Not Recommended)

While you requested Excel support, I recommend against using Excel as a database for this application because:

1. **Concurrency Issues**: Excel files lock when opened, preventing multi-user access
2. **Performance**: Poor performance with many records
3. **Reliability**: No transaction support, prone to corruption
4. **Security**: No built-in security features

However, if you must use Excel for data storage:

### Option 1: Excel as Data Export/Import Only

Keep SQLite/SQL Server for the database, but add Excel import/export features:

```csharp
// Install package
// dotnet add package EPPlus

using OfficeOpenXml;

public async Task<IActionResult> ExportToExcel()
{
    var files = await _context.FileItems.Include(f => f.Category).ToListAsync();
    
    using var package = new ExcelPackage();
    var worksheet = package.Workbook.Worksheets.Add("Files");
    
    worksheet.Cells[1, 1].Value = "File Name";
    worksheet.Cells[1, 2].Value = "Category";
    worksheet.Cells[1, 3].Value = "Size (KB)";
    worksheet.Cells[1, 4].Value = "Uploaded Date";
    
    int row = 2;
    foreach (var file in files)
    {
        worksheet.Cells[row, 1].Value = file.FileName;
        worksheet.Cells[row, 2].Value = file.Category.Name;
        worksheet.Cells[row, 3].Value = file.FileSize / 1024.0;
        worksheet.Cells[row, 4].Value = file.UploadedDate;
        row++;
    }
    
    return File(package.GetAsByteArray(), 
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "FileGallery_Export.xlsx");
}
```

### Option 2: Access Database (Better Alternative to Excel)

If you prefer a file-based database like Excel, use Microsoft Access instead:

```bash
dotnet add package System.Data.OleDb
```

Update `appsettings.json`:
```json
"ConnectionStrings": {
  "DefaultConnection": "Provider=Microsoft.ACE.OLEDB.12.0;Data Source=FileGallery.accdb;"
}
```

**Note**: Requires Microsoft Access Database Engine installed on the server.

---

## Backup and Restore

### SQLite Backup

```bash
# Simple file copy
copy FileGallery.db FileGallery_backup_20240101.db

# Or use PowerShell
Copy-Item "FileGallery.db" -Destination "Backups\FileGallery_$(Get-Date -Format 'yyyyMMdd_HHmmss').db"
```

### SQL Server Backup

```sql
BACKUP DATABASE FileGallery 
TO DISK = 'C:\Backups\FileGallery.bak'
WITH FORMAT, COMPRESSION;
```

### Restore from Backup

**SQLite**:
```bash
copy FileGallery_backup.db FileGallery.db
```

**SQL Server**:
```sql
RESTORE DATABASE FileGallery 
FROM DISK = 'C:\Backups\FileGallery.bak'
WITH REPLACE;
```

---

## Scheduled Backup Script

Create a scheduled task in Windows to run this PowerShell script:

```powershell
# Backup-FileGallery.ps1
$backupDir = "C:\Backups\FileGallery"
$sourceDb = "C:\inetpub\FileGallery\FileGallery.db"
$sourceFiles = "C:\inetpub\FileGallery\wwwroot\uploads"

# Create backup directory
New-Item -Path $backupDir -ItemType Directory -Force | Out-Null

# Backup database
$dbBackup = Join-Path $backupDir "FileGallery_$(Get-Date -Format 'yyyyMMdd_HHmmss').db"
Copy-Item $sourceDb -Destination $dbBackup

# Backup uploaded files (optional, compress)
$filesBackup = Join-Path $backupDir "Uploads_$(Get-Date -Format 'yyyyMMdd_HHmmss').zip"
Compress-Archive -Path $sourceFiles -DestinationPath $filesBackup

# Delete backups older than 30 days
Get-ChildItem $backupDir -Filter "*.db" | Where-Object {$_.CreationTime -lt (Get-Date).AddDays(-30)} | Remove-Item
Get-ChildItem $backupDir -Filter "*.zip" | Where-Object {$_.CreationTime -lt (Get-Date).AddDays(-30)} | Remove-Item

Write-Host "Backup completed successfully!" -ForegroundColor Green
```

Schedule with Task Scheduler:
```powershell
# Run as Administrator
$action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-File C:\Scripts\Backup-FileGallery.ps1"
$trigger = New-ScheduledTaskTrigger -Daily -At 2am
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName "FileGallery Backup" -Action $action -Trigger $trigger -Principal $principal
```

---

## Database Maintenance

### SQLite Optimization

```sql
-- Vacuum database (reclaim space)
VACUUM;

-- Analyze for query optimization
ANALYZE;
```

Run via C#:
```csharp
using var connection = new SqliteConnection("Data Source=FileGallery.db");
connection.Open();

var vacuumCmd = connection.CreateCommand();
vacuumCmd.CommandText = "VACUUM;";
vacuumCmd.ExecuteNonQuery();

var analyzeCmd = connection.CreateCommand();
analyzeCmd.CommandText = "ANALYZE;";
analyzeCmd.ExecuteNonQuery();
```

### SQL Server Maintenance

```sql
-- Update statistics
UPDATE STATISTICS Categories;
UPDATE STATISTICS FileItems;
UPDATE STATISTICS AppSettings;

-- Rebuild indexes
ALTER INDEX ALL ON Categories REBUILD;
ALTER INDEX ALL ON FileItems REBUILD;
ALTER INDEX ALL ON AppSettings REBUILD;

-- Shrink database (use cautiously)
DBCC SHRINKDATABASE (FileGallery, 10);
```

---

## Monitoring Database Size

```powershell
# Monitor SQLite database size
$dbPath = "C:\inetpub\FileGallery\FileGallery.db"
$dbSize = (Get-Item $dbPath).Length / 1MB
Write-Host "Database size: $($dbSize.ToString('N2')) MB"

# Alert if database exceeds 100MB
if ($dbSize -gt 100) {
    Write-Host "WARNING: Database is getting large!" -ForegroundColor Yellow
    # Send email alert or log to event viewer
}
```

---

This migration guide helps you transition between different database systems while maintaining data integrity.