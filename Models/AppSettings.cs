using System.ComponentModel.DataAnnotations;

namespace FileGallery.Models
{
    public class AppSettings
    {
        [Key]
        public int SettingId { get; set; }

        [Required]
        [StringLength(100)]
        public string SettingKey { get; set; } = string.Empty;

        [StringLength(1000)]
        public string? SettingValue { get; set; }

        public DateTime LastModified { get; set; }
    }
}