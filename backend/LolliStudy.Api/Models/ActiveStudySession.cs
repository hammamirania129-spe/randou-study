
namespace LolliStudy.Api.Models;

public class ActiveStudySession
{
    public int Id { get; set; }

    public int UserId { get; set; }

    public User User { get; set; } = null!;

    public string Subject { get; set; } = "";

    public string Mode { get; set; } = "Focus";

    public DateTime StartedAt { get; set; }

    public DateTime? RunningSince { get; set; }

    public long AccumulatedSeconds { get; set; }

    public int? TargetMinutes { get; set; }

    public string Status { get; set; } = "Running";

    public DateTime? EndedAt { get; set; }

    public int? StudySessionId { get; set; }

    // Synchronisation hors connexion
    public Guid? ClientSessionId { get; set; }

    public DateTime? LastEventAt { get; set; }

    public long Revision { get; set; } = 0;
}
