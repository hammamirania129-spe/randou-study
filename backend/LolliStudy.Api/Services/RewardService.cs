using LolliStudy.Api.Models;

namespace LolliStudy.Api.Services;

public static class RewardService
{
    private static int Setting(string key, int fallback, int max)
    {
        var value = Environment.GetEnvironmentVariable(
            "Rewards__" + key);

        return int.TryParse(value, out int result) &&
               result > 0 && result <= max
            ? result
            : fallback;
    }

    public static int DailyMinimumMinutes { get; } =
        Setting("DailyMinimumMinutes", 30, 1440);

    public static int XpPerMinute { get; } =
        Setting("XpPerMinute", 2, 100);

    public static int XpPerLevel { get; } =
        Setting("XpPerLevel", 500, 100000);

    public static int DailyRewardXP { get; } =
        Setting("DailyRewardXP", 10, 1000);

    public static int FocusMasterMinutes { get; } =
        Setting("FocusMasterMinutes", 600, 1000000);

    public static int NightOwlSessions { get; } =
        Setting("NightOwlSessions", 5, 10000);

    public static int ConsistencyDays { get; } =
        Setting("ConsistencyDays", 7, 365);

    public static int StudyChampionMinutes { get; } =
        Setting("StudyChampionMinutes", 6000, 1000000);

    private static readonly TimeZoneInfo TimeZone =
        TimeZoneInfo.FindSystemTimeZoneById("Africa/Tunis");

    public static DateTime LocalDate(DateTime date)
    {
        return TimeZoneInfo.ConvertTimeFromUtc(
            DateTime.SpecifyKind(date, DateTimeKind.Utc),
            TimeZone
        );
    }

    public static List<StudySession> ValidSessions(
        IEnumerable<StudySession> sessions)
    {
        var now = DateTime.UtcNow;

        return sessions
            .Where(s => s.DurationMinutes > 0 &&
                        s.CreatedAt <= now)
            .ToList();
    }

    public static int CalculateXP(int minutes)
    {
        return Math.Max(0, minutes) * XpPerMinute;
    }

    public static int CalculateLevel(int xp)
    {
        return Math.Max(0, xp) / XpPerLevel + 1;
    }

    public static List<DateTime> GetQualifiedDays(
        IEnumerable<StudySession> sessions)
    {
        return ValidSessions(sessions)
            .GroupBy(s => LocalDate(s.CreatedAt).Date)
            .Where(g => g.Sum(s => s.DurationMinutes)
                        >= DailyMinimumMinutes)
            .Select(g => g.Key)
            .OrderBy(d => d)
            .ToList();
    }

    public static int CalculateDailyRewards(
        IEnumerable<StudySession> sessions)
    {
        return GetQualifiedDays(sessions).Count
            * DailyRewardXP;
    }

    public static int CalculateTotalXP(
        IEnumerable<StudySession> sessions)
    {
        var list = ValidSessions(sessions);

        return list.Sum(s => s.XP)
            + CalculateDailyRewards(list);
    }

    public static int CalculateStreak(
        IEnumerable<StudySession> sessions)
    {
        var days = GetQualifiedDays(sessions).ToHashSet();

        var today = LocalDate(DateTime.UtcNow).Date;

        var day = days.Contains(today)
            ? today
            : today.AddDays(-1);

        int streak = 0;

        while (days.Contains(day))
        {
            streak++;
            day = day.AddDays(-1);
        }

        return streak;
    }

    public static int CalculateBestStreak(
        IEnumerable<StudySession> sessions)
    {
        var days = GetQualifiedDays(sessions);

        int best = 0;
        int current = 0;
        DateTime? previous = null;

        foreach (var day in days)
        {
            current = previous.HasValue &&
                      day == previous.Value.AddDays(1)
                ? current + 1
                : 1;

            best = Math.Max(best, current);
            previous = day;
        }

        return best;
    }

    public static List<string> GetBadges(
        IEnumerable<StudySession> sessions)
    {
        var list = ValidSessions(sessions);
        var badges = new List<string>();

        int totalMinutes = list.Sum(s => s.DurationMinutes);

        if (list.Count > 0)
            badges.Add("🌱 First Step");

        if (totalMinutes >= FocusMasterMinutes)
            badges.Add("🎯 Focus Master");

        int nightSessions = list.Count(s =>
        {
            int hour = LocalDate(s.CreatedAt).Hour;
            return hour >= 22 || hour < 5;
        });

        if (nightSessions >= NightOwlSessions)
            badges.Add("🦉 Night Owl");

        if (CalculateBestStreak(list) >= ConsistencyDays)
            badges.Add("🔥 Consistency");

        if (totalMinutes >= StudyChampionMinutes)
            badges.Add("🏆 Study Champion");

        return badges;
    }

    public static void UpdateUser(
        User user,
        IEnumerable<StudySession> sessions)
    {
        var list = ValidSessions(sessions);

        user.TotalXP = CalculateTotalXP(list);
        user.Level = CalculateLevel(user.TotalXP);
        user.CurrentStreak = CalculateStreak(list);

        user.LastStudyDate = list.Count > 0
            ? list.Max(s => s.CreatedAt)
            : null;
    }
}