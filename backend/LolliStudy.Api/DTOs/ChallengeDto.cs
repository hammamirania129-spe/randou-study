using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.DTOs;

public class ChallengeDto
{
    [Required]
    [StringLength(200)]
    public string Title { get; set; } = "";

    [Range(1, int.MaxValue)]
    public int TargetMinutes { get; set; }

    public DateTime? StartDate { get; set; }

    public DateTime? EndDate { get; set; }

    [Required]
    [RegularExpression(
        "^(TimeGoal|SpeedRace|RankingBattle|StreakChallenge)$")]
    public string Type { get; set; } = "TimeGoal";

    public bool IsCollective { get; set; }

    public DateTime? RegistrationDeadline { get; set; }

    [Range(1, 365)]
    public int RequiredDays { get; set; } = 7;

    [Range(1, 1440)]
    public int DailyMinimumMinutes { get; set; } = 30;

    [Required]
    [StringLength(100)]
    public string TimeZoneId { get; set; } = "Africa/Tunis";
}