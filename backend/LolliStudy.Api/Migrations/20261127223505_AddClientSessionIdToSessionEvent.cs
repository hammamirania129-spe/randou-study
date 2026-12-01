using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace LolliStudy.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddClientSessionIdToSessionEvent : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "ClientSessionId",
                table: "SessionEvents",
                type: "uuid",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ClientSessionId",
                table: "SessionEvents");
        }
    }
}
