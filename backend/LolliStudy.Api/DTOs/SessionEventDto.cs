
using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.DTOs;

public class SessionEventDto
{
    public Guid EventId { get; set; }

    public Guid ClientSessionId { get; set; }

    public int? ActiveStudySessionId { get; set; }

    [Required]
    [RegularExpression("^(start|pause|resume|stop)$")]
    public string Action { get; set; } = "";

    [Required]
    public DateTimeOffset OccurredAt { get; set; }

    [Range(0, long.MaxValue)]
    public long ExpectedRevision { get; set; }

    [StringLength(100)]
    public string? Subject { get; set; }

    [RegularExpression("^(Focus|Pomodoro|Stopwatch)$")]
    public string? Mode { get; set; }

    [Range(1, 1440)]
    public int? TargetMinutes { get; set; }
}

