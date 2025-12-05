# File Gallery System

A comprehensive ASP.NET Core MVC file management and gallery system with Windows Active Directory integration, anonymous uploads, and category-based organization.

## Features

### Public Features
- **Category-based File Organization**: Browse files organized in customizable categories
- **File Preview**: Preview supported file types (PDF, images, Office documents) in popup windows
- **Download Files**: Direct download links for all files
- **Anonymous Upload**: Users can upload files anonymously without authentication
- **Responsive Design**: Bootstrap 5-based responsive UI

### Admin Features
- **Category Management**: Create, edit, delete, and organize categories
- **File Management**: Upload, manage visibility, and delete files
- **Anonymous Upload Review**: Review and approve/reject anonymously uploaded files
- **Windows AD Authentication Control**: Toggle between public access and AD-only access
- **Upload Restrictions**: Configure max file size and allowed file extensions
- **Dashboard**: Overview of system statistics

### Technical Features
- **MVC Architecture**: Clean separation of concerns with ASP.NET Core MVC
- **SQLite Database**: Lightweight, file-based database (easily replaceable with SQL Server)
- **Windows Authentication**: Optional Active Directory integration
- **File Preview Support**: 
  - PDF files (native browser preview)
  - Images (JPG, PNG, GIF)
  - Office documents (Word, Excel, PowerPoint via Office Online Viewer)
  - Text files
- **Secure File Storage**: Organized upload directory structure
- **Admin Portal**: Separate authenticated admin interface

## System Requirements

- Windows Server 2016 or later
- .NET 8.0 Runtime (ASP.NET Core)
- IIS 10 or later
- Active Directory (optional, for authentication features)

## Quick Start

### Development

1. **Clone/Create the project**
2. **Restore packages**:
   ```bash
   dotnet restore
   ```
3. **Run the application**:
   ```bash
   dotnet run
   ```
4. **Access the application**:
   - Public site: `http://localhost:5000`
   - Admin panel: `http://localhost:5000/Admin`

### Production Deployment

See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) for detailed deployment instructions on Windows Server with IIS.

## Project Structure

```
FileGallery/
├── Controllers/
│   ├── HomeController.cs          # Public gallery and anonymous uploads
│   └── AdminController.cs         # Admin management (requires auth)
├── Models/
│   ├── Category.cs                # Category entity
│   ├── FileItem.cs                # File entity
│   └── AppSettings.cs             # Application settings entity
├── Data/
│   └── ApplicationDbContext.cs    # Entity Framework DbContext
├── Views/
│   ├── Home/
│   │   ├── Index.cshtml          # Main gallery view
│   │   └── Preview.cshtml        # File preview window
│   ├── Admin/
│   │   ├── Index.cshtml          # Dashboard
│   │   ├── Categories.cshtml     # Category CRUD
│   │   ├── Files.cshtml          # File management
│   │   ├── AnonymousUploads.cshtml # Review uploads
│   │   └── Settings.cshtml       # System settings
│   └── Shared/
│       └── _Layout.cshtml        # Main layout
├── wwwroot/
│   └── uploads/                   # File storage
│       ├── files/                # Admin uploaded files
│       └── anonymous/            # Anonymous uploads
├── Program.cs                     # Application configuration
├── appsettings.json              # Configuration file
└── web.config                    # IIS configuration
```

## Configuration

### Database

Default: SQLite (file-based, no server required)
- Database file: `FileGallery.db` (auto-created)
- Location: Application root directory

To use SQL Server instead:
1. Update `appsettings.json` connection string
2. Change `Program.cs` to use SQL Server provider
3. Run migrations

### Application Settings

Configurable via Admin Panel → Settings:

| Setting | Description | Default |
|---------|-------------|---------|
| RequireADAuth | Require Windows AD authentication | false |
| MaxUploadSizeMB | Maximum file size for uploads (MB) | 50 |
| AllowedExtensions | Comma-separated list of allowed file types | .pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.jpg,.jpeg,.png,.gif,.txt,.zip,.rar |

## User Guide

### For End Users

1. **Browse Files**: Click on categories in the left sidebar to filter files
2. **Preview Files**: Click on any file to open a preview window
3. **Download Files**: Use the download button in the preview window
4. **Upload Files**: Click the floating upload button (bottom-right) to upload files anonymously

### For Administrators

1. **Access Admin Panel**: Navigate to `/Admin` (requires Windows authentication)
2. **Manage Categories**:
   - Create new categories
   - Edit existing categories
   - Set sort order
   - Enable/disable categories
3. **Manage Files**:
   - Upload files to specific categories
   - Toggle file visibility
   - Delete files
4. **Review Anonymous Uploads**:
   - View all anonymous uploads
   - Download and review files
   - Approve files (moves to a category)
   - Delete inappropriate files
5. **Configure Settings**:
   - Enable/disable AD authentication
   - Set upload size limits
   - Define allowed file extensions

## Security Features

- **Windows Authentication**: Optional AD integration for access control
- **File Extension Validation**: Restrict allowed file types
- **File Size Limits**: Configurable maximum upload size
- **Admin Authorization**: Admin panel requires authentication
- **Anonymous Upload Isolation**: Anonymous uploads stored separately and hidden until approved
- **XSS Protection**: ASP.NET Core built-in protections
- **CSRF Protection**: Anti-forgery tokens on forms

## Supported File Types

### Preview Support
- **PDF**: Native browser preview
- **Images**: JPG, JPEG, PNG, GIF
- **Office Documents**: DOC, DOCX, XLS, XLSX, PPT, PPTX (via Office Online Viewer)
- **Text Files**: TXT (inline preview)

### Download Only
- **Archives**: ZIP, RAR
- **Other**: Any file type can be uploaded and downloaded, but may not support preview

## Browser Support

- Microsoft Edge (recommended for Windows Authentication)
- Google Chrome
- Mozilla Firefox
- Safari

**Note**: For Windows Authentication, users must be on the domain and the site should be in the browser's "Local Intranet" zone.

## API Endpoints

### Public Endpoints
- `GET /` - Main gallery page
- `GET /?categoryId={id}` - Filter by category
- `GET /Home/Preview/{id}` - File preview popup
- `GET /Home/Download/{id}` - Download file
- `POST /Home/AnonymousUpload` - Upload file anonymously

### Admin Endpoints (Authenticated)
- `GET /Admin` - Dashboard
- `GET /Admin/Categories` - Manage categories
- `POST /Admin/CreateCategory` - Create category
- `POST /Admin/UpdateCategory` - Update category
- `POST /Admin/DeleteCategory` - Delete category
- `GET /Admin/Files` - Manage files
- `POST /Admin/UploadFile` - Upload file
- `POST /Admin/ToggleFileVisibility` - Show/hide file
- `POST /Admin/DeleteFile` - Delete file
- `GET /Admin/AnonymousUploads` - Review uploads
- `GET /Admin/DownloadAnonymous/{id}` - Download anonymous upload
- `POST /Admin/ApproveAnonymousFile` - Approve upload
- `GET /Admin/Settings` - View settings
- `POST /Admin/UpdateSetting` - Update setting

## Troubleshooting

### Common Issues

**Files won't upload**
- Check folder permissions (IIS_IUSRS needs Write access)
- Verify upload size limits in settings and web.config
- Check file extension is allowed

**Office preview doesn't work**
- Requires internet access (uses Microsoft's online viewer)
- File must be publicly accessible (not behind authentication)
- Try downloading and opening locally

**Admin panel authentication fails**
- Ensure Windows Authentication is enabled in IIS
- Verify user is on the domain
- Add site to IE/Edge "Local Intranet" zone

**Database errors**
- Ensure IIS_IUSRS has Write permissions on application directory
- Check SQLite DLLs are present
- Verify connection string in appsettings.json

## License

This is a custom-built solution. Modify and use as needed for your organization.

## Support

For deployment issues, see [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md).

For technical issues:
1. Check application logs in `logs` folder
2. Review IIS logs
3. Check Windows Event Viewer

## Future Enhancements

Potential features to consider:
- User-specific file access control
- File versioning
- Search functionality
- Bulk file operations
- Email notifications for anonymous uploads
- File metadata and tagging
- Audit logging
- Integration with SharePoint or OneDrive

---

**Version**: 1.0  
**Framework**: ASP.NET Core 8.0 MVC  
**Database**: SQLite (configurable to SQL Server)  
**Authentication**: Windows (Active Directory)