using Microsoft.EntityFrameworkCore;

namespace LiaoAdmin.Api.Data;

public sealed class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<AdminUser> Users => Set<AdminUser>();
    public DbSet<AdminSession> Sessions => Set<AdminSession>();
    public DbSet<AuthFlow> AuthFlows => Set<AuthFlow>();
    public DbSet<SettingEntry> Settings => Set<SettingEntry>();
    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<AdminUser>(e =>
        {
            e.ToTable("users");
            e.HasKey(x => x.Id);
            e.Property(x => x.DiscordId).HasMaxLength(32).IsRequired();
            e.Property(x => x.Username).HasMaxLength(128).IsRequired();
            e.Property(x => x.GlobalName).HasMaxLength(128);
            e.Property(x => x.GuildNick).HasMaxLength(128);
            e.Property(x => x.AvatarHash).HasMaxLength(128);
            e.HasIndex(x => x.DiscordId).IsUnique();
        });

        modelBuilder.Entity<AdminSession>(e =>
        {
            e.ToTable("sessions");
            e.HasKey(x => x.Id);
            e.Property(x => x.TokenHash).HasMaxLength(128).IsRequired();
            e.Property(x => x.Ip).HasMaxLength(64);
            e.HasIndex(x => x.TokenHash).IsUnique();
            e.HasIndex(x => x.UserId);
            e.HasOne(x => x.User).WithMany(x => x.Sessions).HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<AuthFlow>(e =>
        {
            e.ToTable("auth_flows");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasMaxLength(128);
            e.Property(x => x.State).HasMaxLength(128).IsRequired();
            e.Property(x => x.CodeVerifier).HasMaxLength(256).IsRequired();
            e.Property(x => x.Platform).HasMaxLength(32).IsRequired();
            e.Property(x => x.Status).HasMaxLength(32).IsRequired();
            e.Property(x => x.Ip).HasMaxLength(64);
            e.Property(x => x.AuthorizedDiscordUserId).HasMaxLength(32);
            e.Property(x => x.Username).HasMaxLength(128);
            e.Property(x => x.GlobalName).HasMaxLength(128);
            e.Property(x => x.GuildNick).HasMaxLength(128);
            e.Property(x => x.AvatarHash).HasMaxLength(128);
            e.Property(x => x.ErrorCode).HasMaxLength(64);
            e.Property(x => x.ErrorMessage).HasMaxLength(512);
            e.HasIndex(x => x.State).IsUnique();
            e.HasIndex(x => x.ExpiresAtUtc);
        });

        modelBuilder.Entity<SettingEntry>(e =>
        {
            e.ToTable("settings");
            e.HasKey(x => x.Key);
            e.Property(x => x.Key).HasMaxLength(128);
            e.Property(x => x.UpdatedBy).HasMaxLength(32);
        });

        modelBuilder.Entity<AuditLog>(e =>
        {
            e.ToTable("audit_logs");
            e.HasKey(x => x.Id);
            e.Property(x => x.ActorDiscordId).HasMaxLength(32);
            e.Property(x => x.Action).HasMaxLength(128).IsRequired();
            e.Property(x => x.Result).HasMaxLength(32).IsRequired();
            e.Property(x => x.Ip).HasMaxLength(64);
            e.HasIndex(x => x.CreatedAtUtc);
        });
    }
}
