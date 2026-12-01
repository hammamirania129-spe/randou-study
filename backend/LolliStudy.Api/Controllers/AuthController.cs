using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Authorization;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using LolliStudy.Api.Data;
using LolliStudy.Api.DTOs;
using LolliStudy.Api.Models;
using LolliStudy.Api.Services;

namespace LolliStudy.Api.Controllers
{
    [ApiController]
    [Route("api/auth")]
    public class AuthController : ControllerBase
    {
        private readonly AppDbContext _context;
        private readonly IConfiguration _configuration;
        private readonly PasswordHasher<User> _passwordHasher = new();

        public AuthController(
            AppDbContext context,
            IConfiguration configuration)
        {
            _context = context;
            _configuration = configuration;
        }

        [HttpPost("register")]
        public async Task<IActionResult> Register(RegisterDto dto)
        {
            var email = dto.Email.Trim().ToLowerInvariant();

            if (string.IsNullOrWhiteSpace(dto.Username))
            {
                return BadRequest(new
                {
                    message = "Le pseudonyme est obligatoire."
                });
            }

            if (await _context.Users.AnyAsync(u => u.Email == email))
            {
                return Conflict(new
                {
                    message = "Cet email est déjà utilisé."
                });
            }

            var user = new User
            {
                Username = dto.Username.Trim(),
                FirstName = dto.FirstName?.Trim() ?? "",
                LastName = dto.LastName?.Trim() ?? "",
                Email = email,

                Country = string.IsNullOrWhiteSpace(dto.Country)
                    ? "Tunisie"
                    : dto.Country.Trim(),

                DailyGoalMinutes = 240,
                Language = "fr",
                Theme = "light",
                NotificationsEnabled = true,
                IsProfilePublic = false,
                IsStatisticsPublic = false,
                IsActivityPublic = false
            };

            user.PasswordHash = _passwordHasher.HashPassword(
                user,
                dto.Password
            );

            _context.Users.Add(user);
            await _context.SaveChangesAsync();

            return Ok(new
            {
                message = "Inscription réussie !",
                user = new
                {
                    user.Id,
                    user.Username,
                    user.FirstName,
                    user.LastName,
                    user.Email,
                    user.Country,
                    user.TotalXP,
                    user.Level
                }
            });
        }

        [HttpPost("login")]
        public async Task<IActionResult> Login(LoginDto dto)
        {
            var email = dto.Email.Trim().ToLowerInvariant();

            var user = await _context.Users
                .FirstOrDefaultAsync(u => u.Email == email);

            if (user == null)
            {
                return Unauthorized(new
                {
                    message = "Email ou mot de passe incorrect."
                });
            }

            var verification = _passwordHasher.VerifyHashedPassword(
                user,
                user.PasswordHash,
                dto.Password
            );

            if (verification == PasswordVerificationResult.Failed)
            {
                return Unauthorized(new
                {
                    message = "Email ou mot de passe incorrect."
                });
            }

            if (verification ==
                PasswordVerificationResult.SuccessRehashNeeded)
            {
                user.PasswordHash = _passwordHasher.HashPassword(
                    user,
                    dto.Password
                );
            }

            // Actualisation automatique des récompenses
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

            await _context.SaveChangesAsync();

            // Création du token JWT
            var claims = new[]
            {
                new Claim(
                    ClaimTypes.NameIdentifier,
                    user.Id.ToString()
                ),
                new Claim(ClaimTypes.Name, user.Username),
                new Claim(ClaimTypes.Email, user.Email)
            };

            var jwtKey = Convert.FromBase64String(
                _configuration["Jwt:Key"]!
            );

            var signingKey = new SymmetricSecurityKey(jwtKey);

            var credentials = new SigningCredentials(
                signingKey,
                SecurityAlgorithms.HmacSha256
            );

            var token = new JwtSecurityToken(
                issuer: _configuration["Jwt:Issuer"],
                audience: _configuration["Jwt:Audience"],
                claims: claims,
                expires: DateTime.UtcNow.AddHours(24),
                signingCredentials: credentials
            );

            var tokenString = new JwtSecurityTokenHandler()
                .WriteToken(token);

            return Ok(new
            {
                message = "Connexion réussie !",
                token = tokenString,
                user = new
                {
                    user.Id,
                    user.Username,
                    user.FirstName,
                    user.LastName,
                    user.Email,
                    user.Country,
                    user.PhotoUrl,
                    user.TotalXP,
                    user.Level,
                    user.CurrentStreak,
                    user.LastStudyDate,
                    user.DailyGoalMinutes,
                    user.Language,
                    user.Theme,
                    user.NotificationsEnabled,
                    user.IsProfilePublic,
                    user.IsStatisticsPublic,
                    user.IsActivityPublic,
                    badges
                }
            });
        }

        [Authorize]
        [HttpGet("me")]
        public async Task<IActionResult> Me()
        {
            var userId = User.FindFirstValue(
                ClaimTypes.NameIdentifier
            );

            if (!int.TryParse(userId, out var id))
                return Unauthorized();

            var user = await _context.Users
                .AsNoTracking()
                .FirstOrDefaultAsync(u => u.Id == id);

            if (user == null)
                return Unauthorized();

            return Ok(new
            {
                message = "Token JWT valide !",
                userId,
                user.Username,
                user.Email
            });
        }
    }
}