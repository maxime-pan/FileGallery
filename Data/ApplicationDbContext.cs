using Microsoft.EntityFrameworkCore;
using FileGallery.Models;

namespace FileGallery.Data
{
    public class ApplicationDbContext : DbContext
    {
        public ApplicationDbContext(DbContextOptions<ApplicationDbContext> options)
            : base(options)
        {
        }
        
        public DbSet<Category> Categories { get; set; }
        public DbSet<FileItem> FileItems { get; set; }
        public DbSet<AppSettings> AppSettings { get; set; }
        
        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);
            
            // Seed default settings
            modelBuilder.Entity<AppSettings>().HasData(
                new AppSettings { SettingId = 1, SettingKey = "RequireADAuth", SettingValue = "false", LastModified = DateTime.Now },
                new AppSettings { SettingId = 2, SettingKey = "MaxUploadSizeMB", SettingValue = "50", LastModified = DateTime.Now },
                new AppSettings { SettingId = 3, SettingKey = "AllowedExtensions", SettingValue = ".pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.jpg,.jpeg,.png,.gif,.txt,.zip,.rar", LastModified = DateTime.Now }
            );
            
            // Seed default category
            modelBuilder.Entity<Category>().HasData(
                new Category { CategoryId = 1, Name = "General", Description = "General files", SortOrder = 1, IsActive = true, CreatedDate = DateTime.Now }
            );
        }
    }
}