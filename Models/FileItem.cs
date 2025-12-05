using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace FileGallery.Models
{
    public class FileItem
    {
        [Key]
        public int FileId { get; set; }

        [Required]
        [StringLength(500)]
        public string FileName { get; set; } = string.Empty;

        [Required]
        [StringLength(1000)]
        public string FilePath { get; set; } = string.Empty;

        [StringLength(50)]
        public string FileExtension { get; set; } = string.Empty;

        public long FileSize { get; set; }

        public int CategoryId { get; set; }

        [ForeignKey("CategoryId")]
        public virtual Category? Category { get; set; }

        public bool IsVisible { get; set; }

        public bool IsAnonymousUpload { get; set; }

        public DateTime UploadedDate { get; set; }

        [StringLength(200)]
        public string? UploadedBy { get; set; }
    }
}