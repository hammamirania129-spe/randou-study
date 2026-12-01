using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.DTOs
{
    public class UpdateProfileDto
    {
        [Required]
        [MaxLength(100)]
        public string Username { get; set; } = string.Empty;

        [MaxLength(100)]
        public string? FirstName { get; set; }

        [MaxLength(100)]
        public string? LastName { get; set; }

        [Required]
        [MaxLength(100)]
        public string Country { get; set; } = string.Empty;

        [Range(1, 1440)]
        public int? DailyGoalMinutes { get; set; }

        [RegularExpression("^(fr|en|ar)$")]
        public string? Language { get; set; }

        [RegularExpression("^(light|dark|system)$")]
        public string? Theme { get; set; }

        public bool? NotificationsEnabled { get; set; }

        public bool? IsProfilePublic { get; set; }

        public bool? IsStatisticsPublic { get; set; }

        public bool? IsActivityPublic { get; set; }
    }
}