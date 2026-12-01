using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace LolliStudy.Api.Migrations
{
    public partial class InitializeProfileDefaults : Migration
    {
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(@"
                UPDATE ""Users""
                SET
                    ""DailyGoalMinutes"" = 240,
                    ""Language"" = 'fr',
                    ""Theme"" = 'light',
                    ""NotificationsEnabled"" = TRUE
                WHERE ""DailyGoalMinutes"" = 0
                  AND ""Language"" = ''
                  AND ""Theme"" = '';
            ");
        }

        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // Conservation des préférences utilisateur.
        }
    }
}
