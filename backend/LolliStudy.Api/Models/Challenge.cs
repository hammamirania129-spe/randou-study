namespace LolliStudy.Api.Models;

public class Challenge
{
    public int Id { get; set; }

    public int UserId { get; set; }

    public User User { get; set; } = null!;

    public string Title { get; set; } = "";

    public int TargetMinutes { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public DateTime? StartDate { get; set; }

    public DateTime? EndDate { get; set; }

    public string Type { get; set; } = "TimeGoal";

    public bool IsCollective { get; set; }

    public string? JoinCode { get; set; }

    public DateTime? RegistrationDeadline { get; set; }

    public int RequiredDays { get; set; } = 7;

    public int DailyMinimumMinutes { get; set; } = 30;

    public string TimeZoneId { get; set; } = "Africa/Tunis";
}