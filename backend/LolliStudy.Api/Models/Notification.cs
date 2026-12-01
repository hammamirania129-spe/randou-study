using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.Models;

public class Notification
{
    public int Id { get; set; }

    public int UserId { get; set; }

    public User User { get; set; } = null!;

    [MaxLength(50)]
    public string Type { get; set; } = "";

    [MaxLength(200)]
    public string Title { get; set; } = "";

    [MaxLength(1000)]
    public string Message { get; set; } = "";

    public int? ChallengeId { get; set; }

    public bool IsRead { get; set; } = false;

    public DateTime CreatedAt { get; set; } =
        DateTime.UtcNow;
}