using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.DTOs
{
    public class StudySessionDto
    {
        [Required]
        public string Subject { get; set; } = string.Empty;

        [Range(1, 1440)]
        public int DurationMinutes { get; set; }
    }
}