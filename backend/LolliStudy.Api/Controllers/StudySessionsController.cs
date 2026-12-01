using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.DTOs;
using LolliStudy.Api.Models;
using LolliStudy.Api.Services;

namespace LolliStudy.Api.Controllers;

[Route("api/[controller]")]
[ApiController]
[Authorize]
public class StudySessionsController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IConfiguration _configuration;

    public StudySessionsController(
        AppDbContext context,
        IConfiguration configuration)
    {
        _context = context;
        _configuration = configuration;
    }

    [HttpPost]
    public async Task<IActionResult> AddSession(
        StudySessionDto dto)
    {
        bool allowLegacy =
            _configuration.GetValue<bool>(
                "Sessions:AllowLegacyManual", false);

        if (!allowLegacy)
        {
            return BadRequest(new
            {
                message =
                    "Utilisez le timer serveur pour enregistrer une séance."
            });
        }

        var userIdValue = User.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!int.TryParse(userIdValue, out int userId))
            return Unauthorized();

        if (dto.DurationMinutes <= 0 ||
            dto.DurationMinutes > 1440 ||
            string.IsNullOrWhiteSpace(dto.Subject))
        {
            return BadRequest(new
            {
                message = "Séance invalide."
            });
        }

        var user = await _context.Users.FindAsync(userId);

        if (user == null)
            return Unauthorized();

        bool hasActiveSession =
            await _context.ActiveStudySessions.AnyAsync(s =>
                s.UserId == userId &&
                (s.Status == "Running" ||
                 s.Status == "Paused"));

        if (hasActiveSession)
        {
            return Conflict(new
            {
                message = "Une séance est déjà active."
            });
        }

        var session = new StudySession
        {
            UserId = userId,
            Subject = dto.Subject.Trim(),
            DurationMinutes = dto.DurationMinutes,
            XP = RewardService.CalculateXP(
                dto.DurationMinutes),
            CreatedAt = DateTime.UtcNow
        };

        var sessions = await _context.StudySessions
            .Where(s => s.UserId == userId)
            .ToListAsync();

        sessions.Add(session);

        _context.StudySessions.Add(session);

        RewardService.UpdateUser(user, sessions);

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Session enregistrée avec succès.",
            session.Id,
            session.Subject,
            session.DurationMinutes,
            session.XP,
            session.CreatedAt,
            user.TotalXP,
            user.Level,
            user.CurrentStreak,
            user.LastStudyDate
        });
    }

    [HttpGet]
    public async Task<IActionResult> GetSessions()
    {
        var userIdValue = User.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!int.TryParse(userIdValue, out int userId))
            return Unauthorized();

        var now = DateTime.UtcNow;

        var sessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s =>
                s.UserId == userId &&
                s.DurationMinutes > 0 &&
                s.CreatedAt <= now)
            .OrderByDescending(s => s.CreatedAt)
            .Select(s => new
            {
                s.Id,
                s.Subject,
                s.DurationMinutes,
                s.XP,
                s.CreatedAt
            })
            .ToListAsync();

        return Ok(sessions);
    }
}