
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using System.Data;
using LolliStudy.Api.Data;
using LolliStudy.Api.Models;
using LolliStudy.Api.DTOs;
using LolliStudy.Api.Services;
using Npgsql;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api/sessions")]
[Authorize]
public class SessionsController : ControllerBase
{
    private readonly AppDbContext _context;

    private const int WorkSeconds = 25 * 60;
    private const int BreakSeconds = 5 * 60;

    public SessionsController(AppDbContext context)
    {
        _context = context;
    }

    private int GetUserId()
    {
        return int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );
    }

    private async Task<ActiveStudySession?> GetActive()
    {
        int userId = GetUserId();

        return await _context.ActiveStudySessions
            .FirstOrDefaultAsync(s =>
                s.UserId == userId &&
                (s.Status == "Running" ||
                 s.Status == "Paused"));
    }

    private long GetSeconds(
        ActiveStudySession session,
        DateTime? at = null)
    {
        long seconds = session.AccumulatedSeconds;

        if (session.Status == "Running" &&
            session.RunningSince.HasValue)
        {
            seconds += Math.Max(0, (long)
                ((at ?? DateTime.UtcNow) -
                 session.RunningSince.Value).TotalSeconds);
        }

        return Math.Max(0, seconds);
    }

    private long GetStudySeconds(
        ActiveStudySession session,
        long elapsed)
    {
        if (session.Mode == "Pomodoro")
        {
            int cycle = WorkSeconds + BreakSeconds;

            long completedCycles = elapsed / cycle;
            long remaining = elapsed % cycle;

            return completedCycles * WorkSeconds +
                   Math.Min(remaining, WorkSeconds);
        }

        if (session.TargetMinutes.HasValue &&
            session.Mode == "Focus")
        {
            return Math.Min(
                elapsed,
                session.TargetMinutes.Value * 60L
            );
        }

        return elapsed;
    }

    private object SessionResponse(ActiveStudySession session)
    {
        long elapsed = GetSeconds(session);

        long studySeconds =
            GetStudySeconds(session, elapsed);

        string phase = "Work";
        long remainingSeconds = 0;

        if (session.Mode == "Pomodoro")
        {
            long position =
                elapsed % (WorkSeconds + BreakSeconds);

            if (position < WorkSeconds)
            {
                phase = "Work";
                remainingSeconds = WorkSeconds - position;
            }
            else
            {
                phase = "Break";
                remainingSeconds =
                    WorkSeconds + BreakSeconds - position;
            }
        }
        else if (session.TargetMinutes.HasValue)
        {
            remainingSeconds = Math.Max(
                0,
                session.TargetMinutes.Value * 60L -
                studySeconds
            );
        }

        return new
        {
            session.Id,
            session.ClientSessionId,
            session.Subject,
            session.Mode,
            session.Status,
            session.StartedAt,
            session.RunningSince,
            session.TargetMinutes,
            session.Revision,
            session.LastEventAt,

            elapsedSeconds = elapsed,
            studySeconds,
            phase,
            remainingSeconds,

            completedPomodoros =
                session.Mode == "Pomodoro"
                    ? studySeconds / WorkSeconds
                    : 0,

            targetReached =
                session.Mode == "Focus" &&
                session.TargetMinutes.HasValue &&
                studySeconds >=
                    session.TargetMinutes.Value * 60L,

            serverTime = DateTime.UtcNow
        };
    }

    private static bool IsConcurrencyError(Exception ex)
    {
        if (ex is PostgresException pg)
        {
            return pg.SqlState == "40001" ||
                   pg.SqlState == "23505" ||
                   pg.SqlState == "40P01";
        }

        return ex.InnerException != null &&
               IsConcurrencyError(ex.InnerException);
    }

    private void AddNotification(
        User user,
        string type,
        string title,
        string message)
    {
        if (!user.NotificationsEnabled)
            return;

        _context.Notifications.Add(new Notification
        {
            UserId = user.Id,
            Type = type,
            Title = title,
            Message = message,
            IsRead = false,
            CreatedAt = DateTime.UtcNow
        });
    }

    [HttpPost("start")]
    public async Task<IActionResult> Start(StartSessionDto dto)
    {
        int userId = GetUserId();

        if (string.IsNullOrWhiteSpace(dto.Subject))
            return BadRequest("Matière obligatoire.");

        if (!await _context.Users.AnyAsync(u => u.Id == userId))
            return Unauthorized();

        if (await GetActive() != null)
            return Conflict("Une séance est déjà active.");

        var now = DateTime.UtcNow;

        var session = new ActiveStudySession
        {
            UserId = userId,
            ClientSessionId = dto.ClientSessionId,
            Subject = dto.Subject.Trim(),
            Mode = dto.Mode,
            TargetMinutes = dto.TargetMinutes,
            StartedAt = now,
            LastEventAt = now,
            RunningSince = now,
            AccumulatedSeconds = 0,
            Status = "Running"
        };

        _context.ActiveStudySessions.Add(session);

        try
        {
            await _context.SaveChangesAsync();
        }
        catch (Exception ex) when (IsConcurrencyError(ex))
        {
            return Conflict("Une séance est déjà active.");
        }

        return Ok(SessionResponse(session));
    }

    [HttpGet("active")]
    public async Task<IActionResult> Active()
    {
        var session = await GetActive();

        if (session == null)
            return Ok(new { active = false });

        return Ok(new
        {
            active = true,
            session = SessionResponse(session)
        });
    }

    [HttpPost("pause")]
    public async Task<IActionResult> Pause()
    {
        try
        {
            await using var transaction =
                await _context.Database.BeginTransactionAsync(
                    IsolationLevel.Serializable);

            var session = await GetActive();

            if (session == null)
                return NotFound("Aucune séance active.");

            if (session.Status == "Paused")
                return Ok(SessionResponse(session));

            session.AccumulatedSeconds = GetSeconds(session);
            session.RunningSince = null;
            session.Status = "Paused";
            session.LastEventAt = DateTime.UtcNow;
            session.Revision++;

            await _context.SaveChangesAsync();
            await transaction.CommitAsync();

            return Ok(SessionResponse(session));
        }
        catch (Exception ex) when (IsConcurrencyError(ex))
        {
            return Conflict(
                "Séance modifiée simultanément. Actualisez son état."
            );
        }
    }

    [HttpPost("resume")]
    public async Task<IActionResult> Resume()
    {
        try
        {
            await using var transaction =
                await _context.Database.BeginTransactionAsync(
                    IsolationLevel.Serializable);

            var session = await GetActive();

            if (session == null)
                return NotFound("Aucune séance active.");

            if (session.Status == "Running")
                return Ok(SessionResponse(session));

            session.RunningSince = DateTime.UtcNow;
            session.Status = "Running";
            session.LastEventAt = DateTime.UtcNow;
            session.Revision++;

            await _context.SaveChangesAsync();
            await transaction.CommitAsync();

            return Ok(SessionResponse(session));
        }
        catch (Exception ex) when (IsConcurrencyError(ex))
        {
            return Conflict(
                "Séance modifiée simultanément. Actualisez son état."
            );
        }
    }

    [HttpPost("stop")]
    public async Task<IActionResult> Stop()
    {
        return await CompleteSession(null);
    }

    private async Task<IActionResult> CompleteSession(
        SessionEventDto? evt)
    {
        try
        {
            await using var transaction =
                await _context.Database.BeginTransactionAsync(
                    IsolationLevel.Serializable);

            if (evt != null)
            {
                var existing = await FindEvent(evt);

                if (existing != null)
                    return Replay(existing, evt);
            }

            ActiveStudySession? active;

            if (evt == null)
            {
                active = await GetActive();
            }
            else
            {
                active = await _context.ActiveStudySessions
                    .FirstOrDefaultAsync(s =>
                        s.UserId == GetUserId() &&
                        s.ClientSessionId == evt.ClientSessionId &&
                        (s.Status == "Running" ||
                         s.Status == "Paused"));
            }

            if (active == null)
                return NotFound(
                    "Aucune séance active pour cet identifiant."
                );

            if (evt != null)
            {
                if (evt.ActiveStudySessionId.HasValue &&
                    evt.ActiveStudySessionId.Value != active.Id)
                {
                    return Conflict(
                        "Identifiant de séance invalide."
                    );
                }

                evt.ActiveStudySessionId = active.Id;

                if (!ValidEvent(active, evt))
                    return Conflict(
                        "Evenement incompatible avec la seance."
                    );
            }

            var eventTime = evt?.OccurredAt.UtcDateTime
                ?? DateTime.UtcNow;

            long elapsed = GetSeconds(active, eventTime);
            long seconds = GetStudySeconds(active, elapsed);
            var now = eventTime;

            active.AccumulatedSeconds = elapsed;
            active.RunningSince = null;
            active.EndedAt = now;
            active.Status = "Completed";
            active.LastEventAt = now;
            active.Revision++;

            if (elapsed > 86400)
            {
                var result = new
                {
                    message = "Séance non comptabilisée : durée maximale dépassée.",
                    saved = false,
                    elapsedSeconds = elapsed
                };

                await _context.SaveChangesAsync();

                if (evt != null)
                {
                    StoreEvent(evt, result);
                    await _context.SaveChangesAsync();
                }

                await transaction.CommitAsync();
                return Ok(result);
            }

            int minutes = (int)(seconds / 60);

            if (minutes == 0)
            {
                var result = new
                {
                    message = "Séance terminée, durée inférieure à une minute.",
                    saved = false,
                    elapsedSeconds = elapsed
                };

                await _context.SaveChangesAsync();

                if (evt != null)
                {
                    StoreEvent(evt, result);
                    await _context.SaveChangesAsync();
                }

                await transaction.CommitAsync();
                return Ok(result);
            }

            var user = await _context.Users.FindAsync(GetUserId());

            if (user == null)
                return Unauthorized();

            var previousSessions = await _context.StudySessions
                .Where(s =>
                    s.UserId == user.Id &&
                    s.DurationMinutes > 0 &&
                    s.CreatedAt <= now)
                .ToListAsync();

            RewardService.UpdateUser(user, previousSessions);

            int oldLevel = user.Level;
            int oldStreak = user.CurrentStreak;

            int oldDailyRewards =
                RewardService.CalculateDailyRewards(
                    previousSessions
                );

            var oldBadges = RewardService
                .GetBadges(previousSessions)
                .ToList();

            var studySession = new StudySession
            {
                UserId = user.Id,
                Subject = active.Subject,
                DurationMinutes = minutes,
                XP = RewardService.CalculateXP(minutes),
                CreatedAt = now
            };

            _context.StudySessions.Add(studySession);
            previousSessions.Add(studySession);

            RewardService.UpdateUser(user, previousSessions);

            var badges = RewardService
                .GetBadges(previousSessions)
                .ToList();

            int newDailyRewards =
                RewardService.CalculateDailyRewards(
                    previousSessions
                );

            AddNotification(
                user,
                "SessionCompleted",
                "Séance terminée",
                $"Vous avez étudié {minutes} minute(s) " +
                $"et gagné {studySession.XP} XP."
            );

            if (user.Level > oldLevel)
            {
                AddNotification(
                    user,
                    "LevelUp",
                    "Nouveau niveau !",
                    $"Félicitations, niveau {user.Level} atteint."
                );
            }

            foreach (var badge in badges.Except(oldBadges))
            {
                AddNotification(
                    user,
                    "BadgeUnlocked",
                    "Nouveau badge !",
                    $"Vous avez débloqué : {badge}"
                );
            }

            if (user.CurrentStreak > oldStreak)
            {
                AddNotification(
                    user,
                    "Streak",
                    "Votre streak progresse !",
                    $"{user.CurrentStreak} jour(s) consécutif(s)."
                );
            }

            if (newDailyRewards > oldDailyRewards)
            {
                AddNotification(
                    user,
                    "DailyReward",
                    "Récompense quotidienne !",
                    "Vous avez gagné " +
                    $"{newDailyRewards - oldDailyRewards} XP bonus."
                );
            }

            if (active.Mode == "Pomodoro" &&
                seconds >= WorkSeconds)
            {
                AddNotification(
                    user,
                    "PomodoroCompleted",
                    "Pomodoro terminé !",
                    "Vous avez terminé " +
                    $"{seconds / WorkSeconds} cycle(s) de travail."
                );
            }

            await _context.SaveChangesAsync();

            active.StudySessionId = studySession.Id;

            var resultSaved = new
            {
                message = "Séance enregistrée avec succès.",
                saved = true,
                studySession.Id,
                studySession.Subject,
                studySession.DurationMinutes,
                studySession.XP,
                studySession.CreatedAt,
                elapsedSeconds = elapsed,
                studySeconds = seconds,
                user.TotalXP,
                user.Level,
                user.CurrentStreak,
                dailyRewardXP = newDailyRewards - oldDailyRewards,
                badges
            };

            if (evt != null)
                StoreEvent(evt, resultSaved);

            await _context.SaveChangesAsync();
            await transaction.CommitAsync();

            return Ok(resultSaved);
        }
        catch (Exception ex) when (IsConcurrencyError(ex))
        {
            return Conflict(
                "Modification simultanée. Vérifiez l'état et l'historique."
            );
        }
    }

    private async Task<SessionEvent?> FindEvent(
        SessionEventDto evt)
    {
        return await _context.SessionEvents
            .AsNoTracking()
            .FirstOrDefaultAsync(e =>
                e.UserId == GetUserId() &&
                e.EventId == evt.EventId);
    }

    private IActionResult Replay(
        SessionEvent existing,
        SessionEventDto evt)
    {
        if (existing.Action != evt.Action ||
            existing.ClientSessionId != evt.ClientSessionId ||
            existing.OccurredAt != evt.OccurredAt.UtcDateTime)
        {
            return Conflict(
                "Identifiant evenement deja utilise."
            );
        }

        return Content(existing.ResultJson, "application/json");
    }

    private bool ValidEvent(
        ActiveStudySession session,
        SessionEventDto evt)
    {
        var at = evt.OccurredAt.UtcDateTime;
        var now = DateTime.UtcNow;

        return evt.EventId != Guid.Empty &&
               evt.ClientSessionId != Guid.Empty &&
               session.ClientSessionId == evt.ClientSessionId &&
               (!evt.ActiveStudySessionId.HasValue ||
                session.Id == evt.ActiveStudySessionId.Value) &&
               session.Revision == evt.ExpectedRevision &&
               at >= session.StartedAt &&
               at >= (session.LastEventAt ??
                      session.RunningSince ??
                      session.StartedAt) &&
               at <= now &&
               at >= now.AddHours(-24);
    }

    private void StoreEvent(
        SessionEventDto evt,
        object result)
    {
        _context.SessionEvents.Add(new SessionEvent
        {
            UserId = GetUserId(),
            EventId = evt.EventId,
            ActiveStudySessionId = evt.ActiveStudySessionId,
            ClientSessionId = evt.ClientSessionId,
            Action = evt.Action,
            OccurredAt = evt.OccurredAt.UtcDateTime,
            ReceivedAt = DateTime.UtcNow,
            ResultJson = System.Text.Json.JsonSerializer.Serialize(
                result,
                new System.Text.Json.JsonSerializerOptions(
                    System.Text.Json.JsonSerializerDefaults.Web
                )
            )
        });
    }

    [HttpPost("sync")]
    public async Task<IActionResult> Sync(SessionEventDto evt)
    {
        if (evt.EventId == Guid.Empty ||
            evt.ClientSessionId == Guid.Empty)
        {
            return BadRequest(
                "Identifiants de synchronisation obligatoires."
            );
        }

        if (evt.Action == "stop")
            return await CompleteSession(evt);

        try
        {
            await using var transaction =
                await _context.Database.BeginTransactionAsync(
                    IsolationLevel.Serializable
                );

            var existing = await FindEvent(evt);

            if (existing != null)
                return Replay(existing, evt);

            var at = evt.OccurredAt.UtcDateTime;
            var now = DateTime.UtcNow;

            if (at > now || at < now.AddHours(-24))
                return BadRequest("Date evenement invalide.");

            if (evt.Action == "start")
            {
                if (string.IsNullOrWhiteSpace(evt.Subject))
                    return BadRequest("Matière obligatoire.");

                if (evt.Subject.Length > 100)
                    return BadRequest("Matière trop longue.");

                if (evt.Mode != "Focus" &&
                    evt.Mode != "Pomodoro" &&
                    evt.Mode != "Stopwatch")
                {
                    return BadRequest("Mode invalide.");
                }

                if (evt.TargetMinutes.HasValue &&
                    (evt.TargetMinutes.Value < 1 ||
                     evt.TargetMinutes.Value > 1440))
                {
                    return BadRequest("Durée cible invalide.");
                }

                var sameClientSession =
                    await _context.ActiveStudySessions
                        .FirstOrDefaultAsync(s =>
                            s.UserId == GetUserId() &&
                            s.ClientSessionId == evt.ClientSessionId);

                if (sameClientSession != null)
                    return Conflict(
                        "Cet identifiant de séance existe déjà."
                    );

                if (await GetActive() != null)
                    return Conflict("Une séance est déjà active.");

                var session = new ActiveStudySession
                {
                    UserId = GetUserId(),
                    ClientSessionId = evt.ClientSessionId,
                    Subject = evt.Subject.Trim(),
                    Mode = evt.Mode,
                    TargetMinutes = evt.TargetMinutes,
                    StartedAt = at,
                    RunningSince = at,
                    LastEventAt = at,
                    AccumulatedSeconds = 0,
                    Status = "Running",
                    Revision = 0
                };

                _context.ActiveStudySessions.Add(session);
                await _context.SaveChangesAsync();

                evt.ActiveStudySessionId = session.Id;

                var startResult = SessionResponse(session);
                StoreEvent(evt, startResult);

                await _context.SaveChangesAsync();
                await transaction.CommitAsync();

                return Ok(startResult);
            }

            if (evt.Action != "pause" &&
                evt.Action != "resume")
            {
                return BadRequest("Action invalide.");
            }

            var active = await _context.ActiveStudySessions
                .FirstOrDefaultAsync(s =>
                    s.UserId == GetUserId() &&
                    s.ClientSessionId == evt.ClientSessionId &&
                    (s.Status == "Running" ||
                     s.Status == "Paused"));

            if (active == null)
                return NotFound("Séance active introuvable.");

            if (evt.ActiveStudySessionId.HasValue &&
                evt.ActiveStudySessionId.Value != active.Id)
            {
                return Conflict("Identifiant de séance invalide.");
            }

            evt.ActiveStudySessionId = active.Id;

            if (!ValidEvent(active, evt))
                return Conflict(
                    "Evenement incompatible avec la seance."
                );

            if (evt.Action == "pause" &&
                active.Status == "Running")
            {
                active.AccumulatedSeconds =
                    GetSeconds(active, at);

                active.RunningSince = null;
                active.Status = "Paused";
            }
            else if (evt.Action == "resume" &&
                     active.Status == "Paused")
            {
                active.RunningSince = at;
                active.Status = "Running";
            }
            else
            {
                return Conflict("Transition invalide.");
            }

            active.LastEventAt = at;
            active.Revision++;

            var result = SessionResponse(active);
            StoreEvent(evt, result);

            await _context.SaveChangesAsync();
            await transaction.CommitAsync();

            return Ok(result);
        }
        catch (Exception ex) when (IsConcurrencyError(ex))
        {
            return Conflict("Conflit de synchronisation.");
        }
    }

    [HttpGet("history")]
    public async Task<IActionResult> History()
    {
        int userId = GetUserId();

        var sessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s => s.UserId == userId)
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
