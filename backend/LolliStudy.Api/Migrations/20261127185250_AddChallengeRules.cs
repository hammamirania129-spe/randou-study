using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace LolliStudy.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddChallengeRules : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "DailyMinimumMinutes",
                table: "Challenges",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<DateTime>(
                name: "RegistrationDeadline",
                table: "Challenges",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "RequiredDays",
                table: "Challenges",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "TimeZoneId",
                table: "Challenges",
                type: "text",
                nullable: false,
                defaultValue: "");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DailyMinimumMinutes",
                table: "Challenges");

            migrationBuilder.DropColumn(
                name: "RegistrationDeadline",
                table: "Challenges");

            migrationBuilder.DropColumn(
                name: "RequiredDays",
                table: "Challenges");

            migrationBuilder.DropColumn(
                name: "TimeZoneId",
                table: "Challenges");
        }
    }
}
