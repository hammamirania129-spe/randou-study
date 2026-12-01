namespace LolliStudy.Api.Models;

public class StudySession
{
    public int Id { get; set; }

    public int UserId { get; set; }

    public User User { get; set; } = null!;

    public string Subject { get; set; } = string.Empty;

    public int DurationMinutes { get; set; }

    public int XP { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}