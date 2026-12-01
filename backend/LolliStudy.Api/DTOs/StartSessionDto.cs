
using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.DTOs;

public class StartSessionDto
{
    [Required]
    [StringLength(100)]
    public string Subject { get; set; } = "";

    [Required]
    [RegularExpression("^(Focus|Pomodoro|Stopwatch)$")]
    public string Mode { get; set; } = "Focus";

    [Range(1, 1440)]
    public int? TargetMinutes { get; set; }

    // Identifiant local pour la synchronisation
    public Guid? ClientSessionId { get; set; }
}
