using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.Services;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api/statistics")]
[Authorize]
public class StatisticsController : ControllerBase
{
    private readonly AppDbContext _context;

    public StatisticsController(AppDbContext context)
    {
        _context = context;
    }

    [HttpGet("dashboard")]
    public async Task<IActionResult> Dashboard()
    {
        int userId = int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );

        var user = await _context.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == userId);

        if (user == null)
            return Unauthorized();

        var now = DateTime.UtcNow;

        var today = RewardService.LocalDate(now).Date;

        var weekStart = today.AddDays(
            -(((int)today.DayOfWeek + 6) % 7));

        var monthStart = new DateTime(
            today.Year, today.Month, 1);

        var sessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s =>
                s.UserId == userId &&
                s.DurationMinutes > 0 &&
                s.CreatedAt <= now)
            .ToListAsync();

        var data = sessions.Select(s => new
        {
            s.Subject,
            s.DurationMinutes,
            s.XP,

            Day = RewardService.LocalDate(
                s.CreatedAt).Date
        }).ToList();

        int totalMinutes =
            data.Sum(s => s.DurationMinutes);

        int todayMinutes = data
            .Where(s => s.Day == today)
            .Sum(s => s.DurationMinutes);

        int dailyGoalMinutes = user.DailyGoalMinutes > 0
            ? user.DailyGoalMinutes
            : 240;

        var daily = data
            .GroupBy(s => s.Day)
            .OrderBy(g => g.Key)
            .Select(g => new
            {
                date = g.Key.ToString("yyyy-MM-dd"),
                totalMinutes =
                    g.Sum(s => s.DurationMinutes)
            })
            .ToList();

        var weekly = Enumerable.Range(0, 7)
            .Select(i =>
            {
                var day = weekStart.AddDays(i);

                return new
                {
                    date = day.ToString("yyyy-MM-dd"),

                    totalMinutes = data
                        .Where(s => s.Day == day)
                        .Sum(s => s.DurationMinutes)
                };
            })
            .ToList();

        var subjects = data
            .GroupBy(s => s.Subject)
            .Select(g => new
            {
                subject = g.Key,

                totalMinutes =
                    g.Sum(s => s.DurationMinutes),

                totalSessions = g.Count()
            })
            .OrderByDescending(s => s.totalMinutes)
            .ToList();

        var heatmap = Enumerable.Range(0, 365)
            .Select(i =>
            {
                var day = today.AddDays(i - 364);

                return new
                {
                    date = day.ToString("yyyy-MM-dd"),

                    totalMinutes = data
                        .Where(s => s.Day == day)
                        .Sum(s => s.DurationMinutes)
                };
            })
            .ToList();

        int totalXP =
            RewardService.CalculateTotalXP(sessions);

        return Ok(new
        {
            totalMinutes,
            todayMinutes,

            weeklyMinutes = data
                .Where(s =>
                    s.Day >= weekStart &&
                    s.Day <= today)
                .Sum(s => s.DurationMinutes),

            monthlyMinutes = data
                .Where(s =>
                    s.Day >= monthStart &&
                    s.Day <= today)
                .Sum(s => s.DurationMinutes),

            totalSessions = data.Count,

            averageMinutes = data.Count == 0
                ? 0
                : Math.Round(
                    (double)totalMinutes / data.Count, 2),

            totalXP,

            level =
                RewardService.CalculateLevel(totalXP),

            currentStreak =
                RewardService.CalculateStreak(sessions),

            bestStreak =
                RewardService.CalculateBestStreak(sessions),

            dailyMinimumMinutes =
                RewardService.DailyMinimumMinutes,

            dailyRewardXP =
                RewardService.DailyRewardXP,

            totalDailyRewardXP =
                RewardService.CalculateDailyRewards(sessions),

            dailyRewardEarned =
                todayMinutes >=
                RewardService.DailyMinimumMinutes,

            dailyGoalMinutes,

            dailyGoalProgress = Math.Min(
                100.0,
                Math.Round(
                    todayMinutes * 100.0 /
                    dailyGoalMinutes, 2)),

            badges = RewardService.GetBadges(sessions),

            daily,
            weekly,
            subjects,
            heatmap
        });
    }
}