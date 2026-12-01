using Microsoft.EntityFrameworkCore;
using LolliStudy.Api.Data;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;
using System.Security.Claims;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseNpgsql(
        builder.Configuration.GetConnectionString(
            "DefaultConnection")));

builder.Services.AddControllers();

builder.Services.AddOpenApi(options =>
{
    options.AddDocumentTransformer(
        (document, context, cancellationToken) =>
    {
        document.Components ??= new OpenApiComponents();

        document.Components.SecuritySchemes ??=
            new Dictionary<string, IOpenApiSecurityScheme>();

        document.Components.SecuritySchemes["Bearer"] =
            new OpenApiSecurityScheme
            {
                Type = SecuritySchemeType.Http,
                Scheme = "bearer",
                BearerFormat = "JWT",
                Description = "Saisir uniquement le token JWT obtenu après Login."
            };

        foreach (var path in document.Paths)
        {
            if (path.Key.Equals(
                    "/api/auth/login",
                    StringComparison.OrdinalIgnoreCase) ||
                path.Key.Equals(
                    "/api/auth/register",
                    StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            if (path.Value.Operations == null)
                continue;

            foreach (var operation in
                     path.Value.Operations.Values)
            {
                operation.Security ??=
                    new List<OpenApiSecurityRequirement>();

                operation.Security.Add(
                    new OpenApiSecurityRequirement
                    {
                        [new OpenApiSecuritySchemeReference(
                            "Bearer", document)] =
                            new List<string>()
                    });
            }
        }

        return Task.CompletedTask;
    });
});

builder.Services.AddCors(options =>
{
    options.AddPolicy("FlutterWeb", policy =>
    {
        policy.WithOrigins("http://localhost:3000")
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

var jwtKey = builder.Configuration["Jwt:Key"]
    ?? throw new InvalidOperationException(
        "JWT Key manquante");

var jwtIssuer = builder.Configuration["Jwt:Issuer"]
    ?? throw new InvalidOperationException(
        "JWT Issuer manquant");

var jwtAudience = builder.Configuration["Jwt:Audience"]
    ?? throw new InvalidOperationException(
        "JWT Audience manquant");

builder.Services
    .AddAuthentication(
        JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters =
            new TokenValidationParameters
            {
                ValidateIssuer = true,
                ValidateAudience = true,
                ValidateLifetime = true,
                ValidateIssuerSigningKey = true,

                ValidIssuer = jwtIssuer,
                ValidAudience = jwtAudience,

                IssuerSigningKey =
                    new SymmetricSecurityKey(
                        Convert.FromBase64String(jwtKey)),

                ClockSkew = TimeSpan.Zero
            };

        options.Events = new JwtBearerEvents
        {
            OnTokenValidated = async context =>
            {
                var claim = context.Principal?
                    .FindFirstValue(
                        ClaimTypes.NameIdentifier);

                if (!int.TryParse(claim, out int userId))
                {
                    context.Fail("Utilisateur invalide.");
                    return;
                }

                var db = context.HttpContext
                    .RequestServices
                    .GetRequiredService<AppDbContext>();

                bool exists = await db.Users
                    .AnyAsync(
                        u => u.Id == userId,
                        context.HttpContext.RequestAborted);

                if (!exists)
                {
                    context.Fail(
                        "Ce compte n'existe plus.");
                }
            }
        };
    });

builder.Services.AddAuthorization();

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();

    app.UseSwaggerUI(options =>
    {
        options.SwaggerEndpoint(
            "/openapi/v1.json",
            "Lolli Study API V1");

        options.RoutePrefix = "swagger";

        options.DocumentTitle = "Lolli Study API";
    });
}

app.UseHttpsRedirection();

app.UseCors("FlutterWeb");

app.UseAuthentication();

app.UseAuthorization();

app.MapControllers();

app.Run();