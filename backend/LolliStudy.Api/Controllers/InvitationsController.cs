using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using System.ComponentModel.DataAnnotations;
using LolliStudy.Api.Data;
using LolliStudy.Api.Models;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api")]
[Authorize]
public class InvitationsController : ControllerBase
{
    private readonly AppDbContext _context;

    public InvitationsController(AppDbContext context)
    {
        _context = context;
    }

    private int GetUserId()
    {
        return int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );
    }

    [HttpPost("challenges/{id:int}/invite")]
    public async Task<IActionResult> Invite(
        int id, InviteRequest request)
    {
        int userId = GetUserId();

        var sender = await _context.Users.FindAsync(userId);

        if (sender == null)
            return Unauthorized();

        var challenge =
            await _context.Challenges.FindAsync(id);

        if (challenge == null)
            return NotFound("Challenge introuvable.");

        if (challenge.UserId != userId)
            return Forbid();

        if (!challenge.IsCollective)
            return BadRequest("Challenge individuel.");

        var now = DateTime.UtcNow;

        var deadline =
            challenge.RegistrationDeadline ??
            challenge.EndDate;

        if ((deadline.HasValue && now >= deadline.Value) ||
            (challenge.EndDate.HasValue &&
             now >= challenge.EndDate.Value))
        {
            return BadRequest("Inscriptions fermées.");
        }

        var email = request.Email.Trim().ToLowerInvariant();

        var recipient = await _context.Users
            .FirstOrDefaultAsync(u => u.Email == email);

        if (recipient == null)
            return NotFound("Utilisateur introuvable.");

        if (recipient.Id == userId)
            return BadRequest("Invitation invalide.");

        bool joined =
            await _context.ChallengeParticipants.AnyAsync(p =>
                p.ChallengeId == id &&
                p.UserId == recipient.Id);

        if (joined)
            return Conflict("Utilisateur déjà inscrit.");

        bool exists =
            await _context.ChallengeInvitations.AnyAsync(i =>
                i.ChallengeId == id &&
                i.RecipientId == recipient.Id);

        if (exists)
            return Conflict("Invitation déjà envoyée.");

        var invitation = new ChallengeInvitation
        {
            ChallengeId = id,
            SenderId = userId,
            RecipientId = recipient.Id
        };

        _context.ChallengeInvitations.Add(invitation);

        if (recipient.NotificationsEnabled)
        {
            _context.Notifications.Add(new Notification
            {
                UserId = recipient.Id,
                ChallengeId = id,
                Type = "ChallengeInvitation",
                Title = "Nouvelle invitation",
                Message = $"{sender.Username} vous invite " +
                          $"au challenge {challenge.Title}."
            });
        }

        try
        {
            await _context.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict("Invitation impossible.");
        }

        return Ok(new
        {
            message = "Invitation envoyée.",
            invitation.Id,
            invitation.Status
        });
    }

    [HttpGet("challenges/invitations")]
    public async Task<IActionResult> GetInvitations()
    {
        int userId = GetUserId();

        var invitations =
            await _context.ChallengeInvitations
                .AsNoTracking()
                .Where(i => i.RecipientId == userId)
                .OrderByDescending(i => i.CreatedAt)
                .Select(i => new
                {
                    i.Id,
                    i.ChallengeId,
                    challengeTitle = i.Challenge.Title,
                    sender = i.Sender.Username,
                    i.Status,
                    i.CreatedAt,
                    i.RespondedAt
                })
                .ToListAsync();

        return Ok(invitations);
    }

    [HttpPost("challenges/invitations/{id:int}/respond")]
    public async Task<IActionResult> Respond(
        int id, InvitationResponse request)
    {
        int userId = GetUserId();

        var recipient =
            await _context.Users.FindAsync(userId);

        if (recipient == null)
            return Unauthorized();

        await using var transaction =
            await _context.Database.BeginTransactionAsync(
                System.Data.IsolationLevel.Serializable);

        var invitation =
            await _context.ChallengeInvitations
                .Include(i => i.Challenge)
                .Include(i => i.Sender)
                .FirstOrDefaultAsync(i =>
                    i.Id == id &&
                    i.RecipientId == userId);

        if (invitation == null)
            return NotFound("Invitation introuvable.");

        if (invitation.Status != "Pending")
            return Conflict("Invitation déjà traitée.");

        var now = DateTime.UtcNow;

        var challenge = invitation.Challenge;

        if (request.Accept)
        {
            var deadline =
                challenge.RegistrationDeadline ??
                challenge.EndDate;

            if ((deadline.HasValue &&
                 now >= deadline.Value) ||
                (challenge.EndDate.HasValue &&
                 now >= challenge.EndDate.Value))
            {
                return BadRequest("Inscriptions fermées.");
            }

            bool joined =
                await _context.ChallengeParticipants
                    .AnyAsync(p =>
                        p.ChallengeId == challenge.Id &&
                        p.UserId == userId);

            if (!joined)
            {
                _context.ChallengeParticipants.Add(
                    new ChallengeParticipant
                    {
                        ChallengeId = challenge.Id,
                        UserId = userId,
                        JoinedAt = now
                    });
            }

            invitation.Status = "Accepted";
        }
        else
        {
            invitation.Status = "Declined";
        }

        invitation.RespondedAt = now;

        if (invitation.Sender.NotificationsEnabled)
        {
            string response = request.Accept
                ? "accepté"
                : "refusé";

            _context.Notifications.Add(new Notification
            {
                UserId = invitation.SenderId,
                ChallengeId = challenge.Id,
                Type = "InvitationResponse",
                Title = "Réponse à votre invitation",
                Message = $"{recipient.Username} a " +
                          $"{response} votre invitation."
            });
        }

        try
        {
            await _context.SaveChangesAsync();
            await transaction.CommitAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict("Veuillez réessayer.");
        }
        catch (Npgsql.PostgresException ex)
            when (ex.SqlState == "40001" ||
                  ex.SqlState == "40P01")
        {
            return Conflict("Veuillez réessayer.");
        }

        return Ok(new
        {
            message = request.Accept
                ? "Invitation acceptée."
                : "Invitation refusée.",

            invitation.Status,
            invitation.ChallengeId
        });
    }

    [HttpGet("notifications")]
    public async Task<IActionResult> GetNotifications()
    {
        int userId = GetUserId();

        var notifications =
            await _context.Notifications
                .AsNoTracking()
                .Where(n => n.UserId == userId)
                .OrderByDescending(n => n.CreatedAt)
                .ToListAsync();

        return Ok(notifications.Select(n => new
        {
            n.Id,
            n.Type,
            n.Title,
            n.Message,
            n.ChallengeId,
            n.IsRead,
            n.CreatedAt
        }));
    }

    [HttpPut("notifications/{id:int}/read")]
    public async Task<IActionResult> MarkAsRead(int id)
    {
        int userId = GetUserId();

        var notification =
            await _context.Notifications
                .FirstOrDefaultAsync(n =>
                    n.Id == id &&
                    n.UserId == userId);

        if (notification == null)
            return NotFound();

        notification.IsRead = true;

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Notification lue."
        });
    }

    [HttpPut("notifications/read-all")]
    public async Task<IActionResult> ReadAll()
    {
        int userId = GetUserId();

        await _context.Notifications
            .Where(n =>
                n.UserId == userId &&
                !n.IsRead)
            .ExecuteUpdateAsync(setters =>
                setters.SetProperty(
                    n => n.IsRead, true));

        return Ok(new
        {
            message = "Toutes les notifications sont lues."
        });
    }
}

public class InviteRequest
{
    [Required]
    [EmailAddress]
    public string Email { get; set; } = "";
}

public class InvitationResponse
{
    public bool Accept { get; set; }
}