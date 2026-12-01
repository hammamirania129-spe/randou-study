using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.DTOs;
using LolliStudy.Api.Services;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api/Profile")]
[Route("api/users/profile")]
[Authorize]
public class ProfileController : ControllerBase
{
    private readonly AppDbContext _context;

    public ProfileController(AppDbContext context)
    {
        _context = context;
    }

    private int GetUserId()
    {
        return int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );
    }

    [HttpGet]
    public async Task<IActionResult> GetProfile()
    {
        var user = await _context.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == GetUserId());

        if (user == null)
            return NotFound("Utilisateur introuvable.");

        var now = DateTime.UtcNow;

        var sessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s =>
                s.UserId == user.Id &&
                s.DurationMinutes > 0 &&
                s.CreatedAt <= now)
            .ToListAsync();

        RewardService.UpdateUser(user, sessions);

        var badges = RewardService.GetBadges(sessions);

        return Ok(new
        {
            user.Id,
            user.Username,
            user.FirstName,
            user.LastName,
            user.Email,
            user.PhotoUrl,

            country = string.IsNullOrWhiteSpace(user.Country)
                ? "Tunisie"
                : user.Country,

            user.DailyGoalMinutes,
            user.Language,
            user.Theme,
            user.NotificationsEnabled,
            user.IsProfilePublic,
            user.IsStatisticsPublic,
            user.IsActivityPublic,

            user.TotalXP,
            user.Level,
            user.CurrentStreak,
            user.LastStudyDate,
            user.CreatedAt,

            totalMinutes = sessions.Sum(s => s.DurationMinutes),
            totalSessions = sessions.Count,

            dailyMinimumMinutes =
                RewardService.DailyMinimumMinutes,

            badges
        });
    }

    [HttpPut]
    public async Task<IActionResult> UpdateProfile(
        UpdateProfileDto dto)
    {
        var user = await _context.Users.FindAsync(GetUserId());

        if (user == null)
            return NotFound("Utilisateur introuvable.");

        if (string.IsNullOrWhiteSpace(dto.Username) ||
            string.IsNullOrWhiteSpace(dto.Country))
        {
            return BadRequest("Informations obligatoires.");
        }

        user.Username = dto.Username.Trim();
        user.Country = dto.Country.Trim();

        if (dto.FirstName != null)
            user.FirstName = dto.FirstName.Trim();

        if (dto.LastName != null)
            user.LastName = dto.LastName.Trim();

        if (dto.DailyGoalMinutes.HasValue)
            user.DailyGoalMinutes = dto.DailyGoalMinutes.Value;

        if (dto.Language != null)
            user.Language = dto.Language;

        if (dto.Theme != null)
            user.Theme = dto.Theme;

        if (dto.NotificationsEnabled.HasValue)
            user.NotificationsEnabled =
                dto.NotificationsEnabled.Value;

        if (dto.IsProfilePublic.HasValue)
            user.IsProfilePublic = dto.IsProfilePublic.Value;

        if (dto.IsStatisticsPublic.HasValue)
            user.IsStatisticsPublic =
                dto.IsStatisticsPublic.Value;

        if (dto.IsActivityPublic.HasValue)
            user.IsActivityPublic = dto.IsActivityPublic.Value;

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Profil modifié avec succès.",

            user.Id,
            user.Username,
            user.FirstName,
            user.LastName,
            user.Email,
            user.Country,
            user.PhotoUrl,

            user.DailyGoalMinutes,
            user.Language,
            user.Theme,
            user.NotificationsEnabled,
            user.IsProfilePublic,
            user.IsStatisticsPublic,
            user.IsActivityPublic
        });
    }
}