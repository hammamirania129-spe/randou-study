using Microsoft.EntityFrameworkCore;
using LolliStudy.Api.Models;

namespace LolliStudy.Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(
        DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public DbSet<User> Users { get; set; }

    public DbSet<StudySession> StudySessions { get; set; }

    public DbSet<Challenge> Challenges { get; set; }

    public DbSet<ChallengeParticipant>
        ChallengeParticipants { get; set; }

    public DbSet<ActiveStudySession>
        ActiveStudySessions { get; set; }

    public DbSet<ChallengeInvitation>
        ChallengeInvitations { get; set; }

    public DbSet<Notification>
        Notifications { get; set; }

    public DbSet<SessionEvent>
        SessionEvents { get; set; }

    protected override void OnModelCreating(
        ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder.Entity<ChallengeParticipant>()
            .HasIndex(p => new
            {
                p.ChallengeId,
                p.UserId
            })
            .IsUnique();

        modelBuilder.Entity<ChallengeParticipant>()
            .HasOne(p => p.Challenge)
            .WithMany()
            .HasForeignKey(p => p.ChallengeId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<ChallengeParticipant>()
            .HasOne(p => p.User)
            .WithMany()
            .HasForeignKey(p => p.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<Challenge>()
            .HasIndex(c => c.JoinCode)
            .IsUnique();

        modelBuilder.Entity<ActiveStudySession>()
            .HasIndex(s => s.UserId)
            .IsUnique()
            .HasFilter(
                "\"Status\" IN ('Running', 'Paused')");

        modelBuilder.Entity<ActiveStudySession>()
            .HasOne(s => s.User)
            .WithMany()
            .HasForeignKey(s => s.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<ChallengeInvitation>()
            .HasIndex(i => new
            {
                i.ChallengeId,
                i.RecipientId
            })
            .IsUnique();

        modelBuilder.Entity<ChallengeInvitation>()
            .HasOne(i => i.Challenge)
            .WithMany()
            .HasForeignKey(i => i.ChallengeId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<ChallengeInvitation>()
            .HasOne(i => i.Sender)
            .WithMany()
            .HasForeignKey(i => i.SenderId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<ChallengeInvitation>()
            .HasOne(i => i.Recipient)
            .WithMany()
            .HasForeignKey(i => i.RecipientId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<Notification>()
            .HasOne(n => n.User)
            .WithMany()
            .HasForeignKey(n => n.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<Notification>()
            .HasIndex(n => new
            {
                n.UserId,
                n.IsRead
            });

        // SYNCHRONISATION HORS CONNEXION

        modelBuilder.Entity<SessionEvent>()
            .HasIndex(e => new
            {
                e.UserId,
                e.EventId
            })
            .IsUnique();

        modelBuilder.Entity<SessionEvent>()
            .HasOne<User>()
            .WithMany()
            .HasForeignKey(e => e.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        modelBuilder.Entity<SessionEvent>()
            .HasIndex(e => new
            {
                e.UserId,
                e.OccurredAt
            });
    }
}