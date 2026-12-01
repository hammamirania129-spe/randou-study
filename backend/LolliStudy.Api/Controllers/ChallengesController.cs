using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.Models;
using LolliStudy.Api.DTOs;

namespace LolliStudy.Api.Controllers;

[Route("api/[controller]")]
[ApiController]
[Authorize]
public class ChallengesController : ControllerBase
{
    private readonly AppDbContext _context;

    public ChallengesController(AppDbContext context)
    {
        _context = context;
    }

    private int GetUserId()
    {
        return int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );
    }

    private string GetType(Challenge c)
    {
        return string.IsNullOrWhiteSpace(c.Type)
            ? "TimeGoal"
            : c.Type;
    }

    private object FormatChallenge(Challenge c)
    {
        return new
        {
            c.Id,
            c.Title,
            c.TargetMinutes,
            c.CreatedAt,
            c.StartDate,
            c.EndDate,
            type = GetType(c),
            c.IsCollective,
            c.JoinCode,
            c.RegistrationDeadline,
            requiredDays = c.RequiredDays > 0
                ? c.RequiredDays : 7,
            dailyMinimumMinutes = c.DailyMinimumMinutes > 0
                ? c.DailyMinimumMinutes : 30,
            timeZoneId = string.IsNullOrWhiteSpace(c.TimeZoneId)
                ? "Africa/Tunis" : c.TimeZoneId
        };
    }

    [HttpPost]
    public async Task<IActionResult> AddChallenge(ChallengeDto dto)
    {
        int userId = GetUserId();

        if (!await _context.Users.AnyAsync(u => u.Id == userId))
            return Unauthorized();

        if (string.IsNullOrWhiteSpace(dto.Title))
            return BadRequest("Titre obligatoire.");

        try
        {
            TimeZoneInfo.FindSystemTimeZoneById(dto.TimeZoneId);
        }
        catch
        {
            return BadRequest("Fuseau horaire invalide.");
        }

        var now = DateTime.UtcNow;

        var start = dto.StartDate?.ToUniversalTime() ?? now;
        var end = dto.EndDate?.ToUniversalTime();

        var deadline =
            dto.RegistrationDeadline?.ToUniversalTime() ?? end;

        if ((dto.IsCollective || dto.Type != "TimeGoal")
            && !end.HasValue)
            return BadRequest("Date de fin obligatoire.");

        if (end.HasValue &&
            (end.Value <= start || end.Value <= now))
            return BadRequest("Date de fin invalide.");

        if (deadline.HasValue &&
            (deadline.Value < now ||
             (end.HasValue && deadline.Value > end.Value)))
            return BadRequest("Date limite d'inscription invalide.");

        if (dto.Type == "StreakChallenge" &&
            end.HasValue &&
            (end.Value - start).TotalDays < dto.RequiredDays - 1)
            return BadRequest("Période insuffisante pour le streak.");

        var challenge = new Challenge
        {
            UserId = userId,
            Title = dto.Title.Trim(),
            TargetMinutes = dto.TargetMinutes,
            CreatedAt = now,
            StartDate = start,
            EndDate = end,
            Type = dto.Type,
            IsCollective = dto.IsCollective,
            JoinCode = dto.IsCollective
                ? Guid.NewGuid().ToString("N")
                : null,
            RegistrationDeadline = deadline,
            RequiredDays = dto.RequiredDays,
            DailyMinimumMinutes = dto.DailyMinimumMinutes,
            TimeZoneId = dto.TimeZoneId
        };

        _context.Challenges.Add(challenge);

        _context.ChallengeParticipants.Add(
            new ChallengeParticipant
            {
                Challenge = challenge,
                UserId = userId,
                JoinedAt = now
            });

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Challenge créé avec succès",
            challenge.Id,
            challenge.Title,
            challenge.TargetMinutes,
            challenge.CreatedAt,
            challenge.StartDate,
            challenge.EndDate,
            challenge.Type,
            challenge.IsCollective,
            challenge.JoinCode,
            challenge.RegistrationDeadline,
            challenge.RequiredDays,
            challenge.DailyMinimumMinutes,
            challenge.TimeZoneId
        });
    }

    [HttpGet]
    public async Task<IActionResult> GetChallenges()
    {
        int userId = GetUserId();

        var challenges = await _context.Challenges
            .Where(c =>
                c.UserId == userId ||
                _context.ChallengeParticipants.Any(p =>
                    p.ChallengeId == c.Id &&
                    p.UserId == userId))
            .OrderByDescending(c => c.CreatedAt)
            .ToListAsync();

        return Ok(challenges.Select(FormatChallenge));
    }

    [HttpPost("{id:int}/join")]
    public async Task<IActionResult> Join(int id)
    {
        var challenge = await _context.Challenges.FindAsync(id);

        if (challenge == null)
            return NotFound();

        int userId = GetUserId();

        if (challenge.UserId != userId &&
            !await _context.ChallengeParticipants.AnyAsync(p =>
                p.ChallengeId == id &&
                p.UserId == userId) &&
            !await _context.ChallengeInvitations.AnyAsync(i =>
                i.ChallengeId == id &&
                i.RecipientId == userId &&
                i.Status == "Accepted"))
        {
            return Forbid();
        }

        return await JoinInternal(challenge);
    }

    [HttpPost("join/{code}")]
    public async Task<IActionResult> JoinByCode(string code)
    {
        var challenge = await _context.Challenges
            .FirstOrDefaultAsync(c => c.JoinCode == code);

        return await JoinInternal(challenge);
    }

    private async Task<IActionResult> JoinInternal(
        Challenge? challenge)
    {
        int userId = GetUserId();

        if (!await _context.Users.AnyAsync(u => u.Id == userId))
            return Unauthorized();

        if (challenge == null)
            return NotFound("Challenge introuvable.");

        if (!challenge.IsCollective)
            return BadRequest("Ce challenge est individuel.");

        bool alreadyJoined =
            challenge.UserId == userId ||
            await _context.ChallengeParticipants.AnyAsync(p =>
                p.ChallengeId == challenge.Id &&
                p.UserId == userId);

        if (alreadyJoined)
            return Ok(new
            {
                message = "Déjà inscrit.",
                challengeId = challenge.Id
            });

        var now = DateTime.UtcNow;

        var deadline =
            challenge.RegistrationDeadline ?? challenge.EndDate;

        if (deadline.HasValue && now >= deadline.Value)
            return BadRequest("Les inscriptions sont fermées.");

        if (challenge.EndDate.HasValue &&
            now >= challenge.EndDate.Value)
            return BadRequest("Challenge terminé.");

        _context.ChallengeParticipants.Add(
            new ChallengeParticipant
            {
                ChallengeId = challenge.Id,
                UserId = userId,
                JoinedAt = now
            });

        try
        {
            await _context.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict("Inscription impossible ou déjà effectuée.");
        }

        return Ok(new
        {
            message = "Challenge rejoint avec succès.",
            challengeId = challenge.Id
        });
    }

    [HttpGet("{id:int}/ranking")]
    public async Task<IActionResult> Ranking(int id)
    {
        int userId = GetUserId();

        var challenge = await _context.Challenges.FindAsync(id);

        if (challenge == null)
            return NotFound("Challenge introuvable.");

        var participants = await _context.ChallengeParticipants
            .Where(p => p.ChallengeId == id)
            .Select(p => new
            {
                p.UserId,

                Username = p.UserId == userId ||
                    (p.User.IsProfilePublic &&
                     p.User.IsStatisticsPublic)
                    ? p.User.Username
                    : "Participant privé",

                p.JoinedAt
            })
            .ToListAsync();

        if (challenge.UserId != userId &&
            !participants.Any(p => p.UserId == userId))
            return Forbid();

        if (!participants.Any(p => p.UserId == challenge.UserId))
        {
            var owner = await _context.Users
                .FindAsync(challenge.UserId);

            if (owner != null)
                participants.Add(new
                {
                    UserId = owner.Id,

                    Username = owner.Id == userId ||
                        (owner.IsProfilePublic &&
                         owner.IsStatisticsPublic)
                        ? owner.Username
                        : "Participant privé",

                    JoinedAt = challenge.CreatedAt
                });
        }

        var start = challenge.StartDate ?? challenge.CreatedAt;
        var now = DateTime.UtcNow;
        var end = challenge.EndDate ?? now;

        if (end > now)
            end = now;

        var ids = participants.Select(p => p.UserId).ToList();

        var sessions = await _context.StudySessions
            .Where(s =>
                ids.Contains(s.UserId) &&
                s.CreatedAt >= start &&
                s.CreatedAt <= end &&
                s.DurationMinutes > 0 &&
                _context.ActiveStudySessions.Any(a =>
                    a.StudySessionId == s.Id &&
                    a.UserId == s.UserId &&
                    a.Status == "Completed"))
            .OrderBy(s => s.CreatedAt)
            .ToListAsync();

        string type = GetType(challenge);

        int requiredDays = challenge.RequiredDays > 0
            ? challenge.RequiredDays : 7;

        int dailyMinimum = challenge.DailyMinimumMinutes > 0
            ? challenge.DailyMinimumMinutes : 30;

        var zone = TimeZoneInfo.FindSystemTimeZoneById(
            string.IsNullOrWhiteSpace(challenge.TimeZoneId)
                ? "Africa/Tunis"
                : challenge.TimeZoneId);

        var results = new List<RankingResult>();

        foreach (var participant in participants)
        {
            var ownSessions = sessions
                .Where(s =>
                    s.UserId == participant.UserId &&
                    s.CreatedAt >= participant.JoinedAt)
                .ToList();

            int total = ownSessions.Sum(s => s.DurationMinutes);

            DateTime? reachedAt = null;
            int cumulative = 0;

            foreach (var session in ownSessions)
            {
                cumulative += session.DurationMinutes;

                if (cumulative >= challenge.TargetMinutes)
                {
                    reachedAt = session.CreatedAt;
                    break;
                }
            }

            var validDays = ownSessions
                .GroupBy(s =>
                    TimeZoneInfo.ConvertTimeFromUtc(
                        s.CreatedAt, zone).Date)
                .Where(g => g.Sum(s => s.DurationMinutes)
                    >= dailyMinimum)
                .Select(g => g.Key)
                .OrderBy(d => d)
                .ToList();

            int streak = 0;
            int bestStreak = 0;
            DateTime? previous = null;

            foreach (var day in validDays)
            {
                streak = previous.HasValue &&
                    day == previous.Value.AddDays(1)
                    ? streak + 1
                    : 1;

                bestStreak = Math.Max(bestStreak, streak);
                previous = day;
            }

            bool completed = type switch
            {
                "StreakChallenge" =>
                    bestStreak >= requiredDays,

                "RankingBattle" =>
                    challenge.EndDate.HasValue &&
                    now >= challenge.EndDate.Value,

                _ => total >= challenge.TargetMinutes
            };

            results.Add(new RankingResult
            {
                UserId = participant.UserId,
                Username = participant.Username,
                TotalMinutes = total,
                ReachedAt = reachedAt,
                StreakDays = bestStreak,
                Completed = completed
            });
        }

        IEnumerable<RankingResult> ordered = type switch
        {
            "SpeedRace" => results
                .OrderByDescending(r => r.ReachedAt.HasValue)
                .ThenBy(r => r.ReachedAt ?? DateTime.MaxValue)
                .ThenByDescending(r => r.TotalMinutes)
                .ThenBy(r => r.UserId),

            "StreakChallenge" => results
                .OrderByDescending(r => r.StreakDays)
                .ThenByDescending(r => r.TotalMinutes)
                .ThenBy(r => r.UserId),

            _ => results
                .OrderByDescending(r => r.TotalMinutes)
                .ThenBy(r => r.UserId)
        };

        return Ok(ordered.Select((r, index) => new
        {
            rank = index + 1,
            r.Username,
            r.TotalMinutes,
            isCurrentUser = r.UserId == userId,
            r.Completed,
            r.StreakDays,
            r.ReachedAt,
            type
        }).ToList());
    }

    private class RankingResult
    {
        public int UserId { get; set; }

        public string Username { get; set; } = "";

        public int TotalMinutes { get; set; }

        public DateTime? ReachedAt { get; set; }

        public int StreakDays { get; set; }

        public bool Completed { get; set; }
    }
}