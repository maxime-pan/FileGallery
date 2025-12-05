using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using FileGallery.Data;
using FileGallery.Models;
using System.Linq;

namespace FileGallery.Controllers
{
    public class HomeController : Controller
    {
        private readonly ApplicationDbContext _context;
        private readonly IWebHostEnvironment _environment;

        public HomeController(ApplicationDbContext context, IWebHostEnvironment environment)
        {
            _context = context;
            _environment = environment;
        }

        public async Task<IActionResult> Index(int? categoryId)
        {
            // Check if AD authentication is required
            var adAuthSetting = await _context.AppSettings
                .FirstOrDefaultAsync(s => s.SettingKey == "RequireADAuth");

            if (adAuthSetting?.SettingValue == "true" && User.Identity?.IsAuthenticated != true)
            {
                return Challenge();
            }

            ViewBag.Categories = await _context.Categories
                .Where(c => c.IsActive)
                .OrderBy(c => c.SortOrder)
                .ToListAsync();

            IQueryable<FileItem> filesQuery = _context.FileItems
                .Include(f => f.Category)
                .Where(f => f.IsVisible && !f.IsAnonymousUpload);

            if (categoryId.HasValue)
            {
                filesQuery = filesQuery.Where(f => f.CategoryId == categoryId.Value);
                ViewBag.SelectedCategoryId = categoryId.Value;
            }

            var files = await filesQuery.OrderBy(f => f.FileName).ToListAsync();

            return View(files);
        }

        public async Task<IActionResult> Preview(int id)
        {
            var file = await _context.FileItems
                .Include(f => f.Category)
                .FirstOrDefaultAsync(f => f.FileId == id && f.IsVisible);

            if (file == null)
                return NotFound();

            return View(file);
        }

        public async Task<IActionResult> Download(int id)
        {
            var file = await _context.FileItems.FindAsync(id);

            if (file == null || !file.IsVisible)
                return NotFound();

            var filePath = Path.Combine(_environment.WebRootPath, file.FilePath);

            if (!System.IO.File.Exists(filePath))
                return NotFound();

            var memory = new MemoryStream();
            using (var stream = new FileStream(filePath, FileMode.Open))
            {
                await stream.CopyToAsync(memory);
            }
            memory.Position = 0;

            return File(memory, GetContentType(file.FileExtension), file.FileName);
        }

        [HttpPost]
        public async Task<IActionResult> AnonymousUpload(IFormFile file)
        {
            if (file == null || file.Length == 0)
                return Json(new { success = false, message = "No file selected" });

            // Get settings
            var maxSizeSetting = await _context.AppSettings
                .FirstOrDefaultAsync(s => s.SettingKey == "MaxUploadSizeMB");
            var allowedExtSetting = await _context.AppSettings
                .FirstOrDefaultAsync(s => s.SettingKey == "AllowedExtensions");

            var maxSizeMB = int.Parse(maxSizeSetting?.SettingValue ?? "50");
            var allowedExtensions = allowedExtSetting?.SettingValue?.Split(',') ?? new string[0];

            var fileExtension = Path.GetExtension(file.FileName).ToLower();

            // Validate file size
            if (file.Length > maxSizeMB * 1024 * 1024)
                return Json(new { success = false, message = $"File size exceeds {maxSizeMB}MB limit" });

            // Validate file extension
            if (!allowedExtensions.Contains(fileExtension))
                return Json(new { success = false, message = $"File type {fileExtension} is not allowed" });

            // Create upload directory
            var uploadDir = Path.Combine(_environment.WebRootPath, "uploads", "anonymous");
            Directory.CreateDirectory(uploadDir);

            // Generate unique filename
            var uniqueFileName = $"{Guid.NewGuid()}{fileExtension}";
            var filePath = Path.Combine(uploadDir, uniqueFileName);

            // Save file
            using (var stream = new FileStream(filePath, FileMode.Create))
            {
                await file.CopyToAsync(stream);
            }

            // Save to database
            var fileItem = new FileItem
            {
                FileName = file.FileName,
                FilePath = $"uploads/anonymous/{uniqueFileName}",
                FileExtension = fileExtension,
                FileSize = file.Length,
                CategoryId = 1, // Default category
                IsVisible = false,
                IsAnonymousUpload = true,
                UploadedDate = DateTime.Now,
                UploadedBy = "Anonymous"
            };

            _context.FileItems.Add(fileItem);
            await _context.SaveChangesAsync();

            return Json(new { success = true, message = "File uploaded successfully" });
        }

        private string GetContentType(string extension)
        {
            return extension.ToLower() switch
            {
                ".pdf" => "application/pdf",
                ".doc" => "application/msword",
                ".docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                ".xls" => "application/vnd.ms-excel",
                ".xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ".ppt" => "application/vnd.ms-powerpoint",
                ".pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
                ".jpg" or ".jpeg" => "image/jpeg",
                ".png" => "image/png",
                ".gif" => "image/gif",
                ".txt" => "text/plain",
                ".zip" => "application/zip",
                ".rar" => "application/x-rar-compressed",
                _ => "application/octet-stream"
            };
        }
    }
}