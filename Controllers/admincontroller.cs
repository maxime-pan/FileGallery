using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using FileGallery.Data;
using FileGallery.Models;

namespace FileGallery.Controllers
{
    [Authorize]
    public class AdminController : Controller
    {
        private readonly ApplicationDbContext _context;
        private readonly IWebHostEnvironment _environment;

        public AdminController(ApplicationDbContext context, IWebHostEnvironment environment)
        {
            _context = context;
            _environment = environment;
        }

        // Dashboard
        public async Task<IActionResult> Index()
        {
            ViewBag.TotalCategories = await _context.Categories.CountAsync();
            ViewBag.TotalFiles = await _context.FileItems.Where(f => !f.IsAnonymousUpload).CountAsync();
            ViewBag.AnonymousUploads = await _context.FileItems.Where(f => f.IsAnonymousUpload).CountAsync();

            return View();
        }

        // Categories Management
        public async Task<IActionResult> Categories()
        {
            var categories = await _context.Categories
                .OrderBy(c => c.SortOrder)
                .ToListAsync();
            return View(categories);
        }

        [HttpPost]
        public async Task<IActionResult> CreateCategory(Category category)
        {
            if (ModelState.IsValid)
            {
                category.CreatedDate = DateTime.Now;
                _context.Categories.Add(category);
                await _context.SaveChangesAsync();
                return Json(new { success = true });
            }
            return Json(new { success = false, message = "Invalid data" });
        }

        [HttpPost]
        public async Task<IActionResult> UpdateCategory(Category category)
        {
            if (ModelState.IsValid)
            {
                _context.Categories.Update(category);
                await _context.SaveChangesAsync();
                return Json(new { success = true });
            }
            return Json(new { success = false, message = "Invalid data" });
        }

        [HttpPost]
        public async Task<IActionResult> DeleteCategory(int id)
        {
            var category = await _context.Categories.FindAsync(id);
            if (category == null)
                return Json(new { success = false, message = "Category not found" });

            // Check if category has files
            var hasFiles = await _context.FileItems.AnyAsync(f => f.CategoryId == id);
            if (hasFiles)
                return Json(new { success = false, message = "Cannot delete category with files" });

            _context.Categories.Remove(category);
            await _context.SaveChangesAsync();
            return Json(new { success = true });
        }

        // Files Management
        public async Task<IActionResult> Files()
        {
            var files = await _context.FileItems
                .Include(f => f.Category)
                .Where(f => !f.IsAnonymousUpload)
                .OrderByDescending(f => f.UploadedDate)
                .ToListAsync();

            ViewBag.Categories = await _context.Categories.Where(c => c.IsActive).ToListAsync();
            return View(files);
        }

        [HttpPost]
        public async Task<IActionResult> UploadFile(IFormFile file, int categoryId)
        {
            if (file == null || file.Length == 0)
                return Json(new { success = false, message = "No file selected" });

            var category = await _context.Categories.FindAsync(categoryId);
            if (category == null)
                return Json(new { success = false, message = "Invalid category" });

            // Create upload directory
            var uploadDir = Path.Combine(_environment.WebRootPath, "uploads", "files");
            Directory.CreateDirectory(uploadDir);

            var fileExtension = Path.GetExtension(file.FileName).ToLower();
            var uniqueFileName = $"{Guid.NewGuid()}{fileExtension}";
            var filePath = Path.Combine(uploadDir, uniqueFileName);

            using (var stream = new FileStream(filePath, FileMode.Create))
            {
                await file.CopyToAsync(stream);
            }

            var fileItem = new FileItem
            {
                FileName = file.FileName,
                FilePath = $"uploads/files/{uniqueFileName}",
                FileExtension = fileExtension,
                FileSize = file.Length,
                CategoryId = categoryId,
                IsVisible = true,
                IsAnonymousUpload = false,
                UploadedDate = DateTime.Now,
                UploadedBy = User.Identity?.Name ?? "Unknown"
            };

            _context.FileItems.Add(fileItem);
            await _context.SaveChangesAsync();

            return Json(new { success = true });
        }

        [HttpPost]
        public async Task<IActionResult> ToggleFileVisibility(int id)
        {
            var file = await _context.FileItems.FindAsync(id);
            if (file == null)
                return Json(new { success = false, message = "File not found" });

            file.IsVisible = !file.IsVisible;
            await _context.SaveChangesAsync();

            return Json(new { success = true, isVisible = file.IsVisible });
        }

        [HttpPost]
        public async Task<IActionResult> DeleteFile(int id)
        {
            var file = await _context.FileItems.FindAsync(id);
            if (file == null)
                return Json(new { success = false, message = "File not found" });

            // Delete physical file
            var filePath = Path.Combine(_environment.WebRootPath, file.FilePath);
            if (System.IO.File.Exists(filePath))
                System.IO.File.Delete(filePath);

            _context.FileItems.Remove(file);
            await _context.SaveChangesAsync();

            return Json(new { success = true });
        }

        // Anonymous Uploads Management
        public async Task<IActionResult> AnonymousUploads()
        {
            var files = await _context.FileItems
                .Where(f => f.IsAnonymousUpload)
                .OrderByDescending(f => f.UploadedDate)
                .ToListAsync();

            return View(files);
        }

        public async Task<IActionResult> DownloadAnonymous(int id)
        {
            var file = await _context.FileItems.FindAsync(id);

            if (file == null || !file.IsAnonymousUpload)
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

            return File(memory, "application/octet-stream", file.FileName);
        }

        [HttpPost]
        public async Task<IActionResult> ApproveAnonymousFile(int id, int categoryId)
        {
            var file = await _context.FileItems.FindAsync(id);
            if (file == null || !file.IsAnonymousUpload)
                return Json(new { success = false, message = "File not found" });

            file.CategoryId = categoryId;
            file.IsVisible = true;
            file.IsAnonymousUpload = false;
            await _context.SaveChangesAsync();

            return Json(new { success = true });
        }

        // Settings Management
        public async Task<IActionResult> Settings()
        {
            var settings = await _context.AppSettings.ToListAsync();
            return View(settings);
        }

        [HttpPost]
        public async Task<IActionResult> UpdateSetting(string key, string value)
        {
            var setting = await _context.AppSettings
                .FirstOrDefaultAsync(s => s.SettingKey == key);

            if (setting == null)
                return Json(new { success = false, message = "Setting not found" });

            setting.SettingValue = value;
            setting.LastModified = DateTime.Now;
            await _context.SaveChangesAsync();

            return Json(new { success = true });
        }
    }
}