using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.Services;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class LeaderboardController : ControllerBase
{
    private readonly AppDbContext _context;

    public LeaderboardController(AppDbContext context)
    {
        _context = context;
    }

    [HttpGet]
    public Task<IActionResult> General()
    {
        return GetRanking("general");
    }

    [HttpGet("weekly")]
    public Task<IActionResult> Weekly()
    {
        return GetRanking("weekly");
    }

    [HttpGet("monthly")]
    public Task<IActionResult> Monthly()
    {
        return GetRanking("monthly");
    }

    private async Task<IActionResult> GetRanking(string period)
    {
        int userId = int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );

        var now = DateTime.UtcNow;

        var today = RewardService.LocalDate(now).Date;

        var monday = today.AddDays(
            -((int)today.DayOfWeek + 6) % 7);

        var month = new DateTime(
            today.Year,
            today.Month,
            1);

        var users = await _context.Users
            .AsNoTracking()
            .Where(u =>
                u.Id == userId ||
                (u.IsProfilePublic &&
                 u.IsStatisticsPublic))
            .ToListAsync();

        if (!users.Any(u => u.Id == userId))
            return Unauthorized();

        var ids = users
            .Select(u => u.Id)
            .ToList();

        var sessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s =>
                ids.Contains(s.UserId) &&
                s.DurationMinutes > 0 &&
                s.CreatedAt <= now &&
                _context.ActiveStudySessions.Any(a =>
                    a.StudySessionId == s.Id &&
                    a.UserId == s.UserId &&
                    a.Status == "Completed"))
            .ToListAsync();

        var lookup = sessions.ToLookup(s => s.UserId);

        var results = users.Select(u =>
        {
            var all = lookup[u.Id].ToList();

            var selected = all.Where(s =>
                period == "general" ||
                RewardService.LocalDate(s.CreatedAt).Date >=
                (period == "weekly" ? monday : month))
                .ToList();

            return new
            {
                u.Id,
                u.Username,

                TotalMinutes = selected.Sum(
                    s => s.DurationMinutes),

                TotalXP = RewardService.CalculateTotalXP(
                    selected),

                Level = RewardService.CalculateLevel(
                    RewardService.CalculateTotalXP(all)),

                IsPublic =
                    u.IsProfilePublic &&
                    u.IsStatisticsPublic
            };
        })
        .OrderByDescending(u => u.TotalMinutes)
        .ThenByDescending(u => u.TotalXP)
        .ThenBy(u => u.Id)
        .ToList();

        int rank = 0;

        return Ok(results.Select(u => new
        {
            rank = u.IsPublic ? ++rank : (int?)null,

            u.Username,
            u.TotalMinutes,
            u.TotalXP,
            u.Level,

            isCurrentUser = u.Id == userId,

            isRanked = u.IsPublic
        }).ToList());
    }
}