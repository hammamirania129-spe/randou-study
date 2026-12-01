using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using LolliStudy.Api.Data;

namespace LolliStudy.Api.Controllers;

[ApiController]
[Route("api/users/profile")]
[Authorize]
public class AccountController : ControllerBase
{
    private readonly AppDbContext _context;

    public AccountController(AppDbContext context)
    {
        _context = context;
    }

    private int GetUserId()
    {
        return int.Parse(
            User.FindFirstValue(ClaimTypes.NameIdentifier)!
        );
    }

    [HttpPost("photo")]
    [RequestSizeLimit(5 * 1024 * 1024)]
    public async Task<IActionResult> UploadPhoto(
        [FromForm] IFormFile photo)
    {
        var user = await _context.Users.FindAsync(
            GetUserId());

        if (user == null)
            return Unauthorized();

        if (photo == null || photo.Length == 0)
            return BadRequest("Photo obligatoire.");

        if (photo.Length > 2 * 1024 * 1024)
            return BadRequest("Photo limitée à 2 Mo.");

        using var stream = new MemoryStream();

        await photo.CopyToAsync(stream);

        var bytes = stream.ToArray();

        bool isJpeg = bytes.Length >= 3 &&
                      bytes[0] == 0xFF &&
                      bytes[1] == 0xD8 &&
                      bytes[2] == 0xFF;

        bool isPng = bytes.Length >= 8 &&
                     bytes[0] == 137 &&
                     bytes[1] == 80 &&
                     bytes[2] == 78 &&
                     bytes[3] == 71 &&
                     bytes[4] == 13 &&
                     bytes[5] == 10 &&
                     bytes[6] == 26 &&
                     bytes[7] == 10;

        if (!isJpeg && !isPng)
            return BadRequest("Formats JPG et PNG uniquement.");

        var folder = Path.Combine(
            AppContext.BaseDirectory,
            "ProfilePhotos");

        Directory.CreateDirectory(folder);

        var path = Path.Combine(
            folder,
            $"{user.Id}.image");

        await System.IO.File.WriteAllBytesAsync(
            path, bytes);

        user.PhotoUrl = "/api/users/profile/photo";

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Photo enregistrée avec succès.",
            user.PhotoUrl
        });
    }

    [HttpGet("photo")]
    public async Task<IActionResult> GetPhoto()
    {
        var user = await _context.Users.FindAsync(
            GetUserId());

        if (user == null)
            return Unauthorized();

        var path = Path.Combine(
            AppContext.BaseDirectory,
            "ProfilePhotos",
            $"{user.Id}.image");

        if (!System.IO.File.Exists(path))
            return NotFound("Aucune photo.");

        var bytes =
            await System.IO.File.ReadAllBytesAsync(path);

        var contentType =
            bytes.Length >= 3 &&
            bytes[0] == 0xFF &&
            bytes[1] == 0xD8
                ? "image/jpeg"
                : "image/png";

        Response.Headers["Cache-Control"] = "no-store";

        return File(bytes, contentType);
    }

    [HttpDelete("photo")]
    public async Task<IActionResult> DeletePhoto()
    {
        var user = await _context.Users.FindAsync(
            GetUserId());

        if (user == null)
            return Unauthorized();

        var path = Path.Combine(
            AppContext.BaseDirectory,
            "ProfilePhotos",
            $"{user.Id}.image");

        if (System.IO.File.Exists(path))
            System.IO.File.Delete(path);

        user.PhotoUrl = null;

        await _context.SaveChangesAsync();

        return Ok(new
        {
            message = "Photo supprimée."
        });
    }

    [HttpDelete]
    public async Task<IActionResult> DeleteAccount(
        [FromBody] DeleteAccountRequest request)
    {
        var userId = GetUserId();

        var user = await _context.Users.FindAsync(userId);

        if (user == null)
            return Unauthorized();

        if (string.IsNullOrWhiteSpace(request.Password))
            return BadRequest("Mot de passe obligatoire.");

        var hasher =
            new Microsoft.AspNetCore.Identity
                .PasswordHasher<Models.User>();

        var verification = hasher.VerifyHashedPassword(
            user,
            user.PasswordHash,
            request.Password);

        if (verification ==
            Microsoft.AspNetCore.Identity
                .PasswordVerificationResult.Failed)
        {
            return Unauthorized(
                "Mot de passe incorrect.");
        }

        await using var transaction =
            await _context.Database.BeginTransactionAsync();

        var challengeIds = await _context.Challenges
            .Where(c => c.UserId == userId)
            .Select(c => c.Id)
            .ToListAsync();

        await _context.ChallengeParticipants
            .Where(p =>
                p.UserId == userId ||
                challengeIds.Contains(p.ChallengeId))
            .ExecuteDeleteAsync();

        await _context.ActiveStudySessions
            .Where(s => s.UserId == userId)
            .ExecuteDeleteAsync();

        await _context.StudySessions
            .Where(s => s.UserId == userId)
            .ExecuteDeleteAsync();

        await _context.Challenges
            .Where(c => c.UserId == userId)
            .ExecuteDeleteAsync();

        _context.Users.Remove(user);

        await _context.SaveChangesAsync();

        await transaction.CommitAsync();

        var path = Path.Combine(
            AppContext.BaseDirectory,
            "ProfilePhotos",
            $"{userId}.image");

        if (System.IO.File.Exists(path))
            System.IO.File.Delete(path);

        return Ok(new
        {
            message = "Compte supprimé définitivement."
        });
    }
}

public class DeleteAccountRequest
{
    public string Password { get; set; } = string.Empty;
}