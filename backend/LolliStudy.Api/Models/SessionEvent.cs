
using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.Models;

public class SessionEvent
{
    public int Id { get; set; }

    public Guid EventId { get; set; }

    public int UserId { get; set; }

    public int? ActiveStudySessionId { get; set; }

    // Identifiant local de la séance
    public Guid? ClientSessionId { get; set; }

    [Required]
    [MaxLength(20)]
    public string Action { get; set; } = "";

    public DateTime OccurredAt { get; set; }

    public DateTime ReceivedAt { get; set; }
        = DateTime.UtcNow;

    [Required]
    public string ResultJson { get; set; } = "{}";
}
