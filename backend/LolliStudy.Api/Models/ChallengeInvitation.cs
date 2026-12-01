using System.ComponentModel.DataAnnotations;

namespace LolliStudy.Api.Models;

public class ChallengeInvitation
{
    public int Id { get; set; }

    public int ChallengeId { get; set; }

    public Challenge Challenge { get; set; } = null!;

    public int SenderId { get; set; }

    public User Sender { get; set; } = null!;

    public int RecipientId { get; set; }

    public User Recipient { get; set; } = null!;

    [MaxLength(20)]
    public string Status { get; set; } = "Pending";

    public DateTime CreatedAt { get; set; } =
        DateTime.UtcNow;

    public DateTime? RespondedAt { get; set; }
}