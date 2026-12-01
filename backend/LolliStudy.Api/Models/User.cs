using System;
using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.Models
{
    public class User
    {
        public int Id { get; set; }

        [Required]
        [MaxLength(100)]
        public string Username { get; set; } = string.Empty;

        [MaxLength(100)]
        public string FirstName { get; set; } = string.Empty;

        [MaxLength(100)]
        public string LastName { get; set; } = string.Empty;

        [Required]
        [EmailAddress]
        public string Email { get; set; } = string.Empty;

        [Required]
        public string PasswordHash { get; set; } = string.Empty;

        [MaxLength(100)]
        public string Country { get; set; } = "Tunisie";

        [MaxLength(500)]
        public string? PhotoUrl { get; set; }

        public int DailyGoalMinutes { get; set; } = 240;

        [MaxLength(10)]
        public string Language { get; set; } = "fr";

        [MaxLength(20)]
        public string Theme { get; set; } = "light";

        public bool NotificationsEnabled { get; set; } = true;

        public bool IsProfilePublic { get; set; } = false;

        public bool IsStatisticsPublic { get; set; } = false;

        public bool IsActivityPublic { get; set; } = false;

        public int TotalXP { get; set; } = 0;

        public int Level { get; set; } = 1;

        public int CurrentStreak { get; set; } = 0;

        public DateTime? LastStudyDate { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}