using AgriAI.Application.DTOs.Auth;
using AgriAI.Application.Interfaces;
using AgriAI.Domain.Entities;
using AgriAI.Infrastructure.Persistence;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;

namespace AgriAI.Infrastructure.Services;

public class AuthService : IAuthService
{
    private readonly AppDbContext _context;
    private readonly IPasswordHasher<User> _passwordHasher;
    private readonly IConfiguration _configuration;
    private readonly IEmailService _emailService;

    public AuthService(
        AppDbContext context,
        IPasswordHasher<User> passwordHasher,
        IConfiguration configuration,
        IEmailService emailService)
    {
        _context = context;
        _passwordHasher = passwordHasher;
        _configuration = configuration;
        _emailService = emailService;
    }

    // REGISTER
    public async Task<AuthResponse> RegisterAsync(RegisterRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var existingUser = await _context.Users
            .AnyAsync(u => u.Email.ToLower() == email);

        if (existingUser)
            throw new InvalidOperationException("Email is already registered.");

        var user = new User
        {
            FullName = request.FullName.Trim(),
            Email = email,
            Phone = request.Phone?.Trim(),
            IsVerified = false
        };

        user.PasswordHash = _passwordHasher.HashPassword(
            user,
            request.Password);

        _context.Users.Add(user);

        await _context.SaveChangesAsync();

        return GenerateAuthResponse(user);
    }

    // LOGIN
    public async Task<AuthResponse> LoginAsync(LoginRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var user = await _context.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == email);

        if (user == null)
            throw new UnauthorizedAccessException(
                "Invalid email or password.");

        var result = _passwordHasher.VerifyHashedPassword(
            user,
            user.PasswordHash,
            request.Password);

        if (result == PasswordVerificationResult.Failed)
            throw new UnauthorizedAccessException(
                "Invalid email or password.");

        return GenerateAuthResponse(user);
    }

    // FORGOT PASSWORD
    public async Task ForgotPasswordAsync(ForgotPasswordRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var user = await _context.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == email);

        // Don't reveal whether the email exists.
        if (user == null)
            return;

        var token = GenerateResetToken();

        user.PasswordResetTokenHash = HashResetToken(token);

        user.PasswordResetTokenExpiresAt =
            DateTime.UtcNow.AddMinutes(15);

        await _context.SaveChangesAsync();

        try
        {
            await _emailService.SendPasswordResetEmailAsync(
                user.Email,
                token);
        }
        catch
        {
            // Remove the reset token if email delivery fails.
            user.PasswordResetTokenHash = null;
            user.PasswordResetTokenExpiresAt = null;

            await _context.SaveChangesAsync();

            throw;
        }
    }

    // RESET PASSWORD
    public async Task ResetPasswordAsync(ResetPasswordRequest request)
    {
        var email = request.Email.Trim().ToLowerInvariant();

        var user = await _context.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == email);

        if (user == null ||
            string.IsNullOrEmpty(user.PasswordResetTokenHash) ||
            user.PasswordResetTokenExpiresAt == null ||
            user.PasswordResetTokenExpiresAt <= DateTime.UtcNow)
        {
            throw new UnauthorizedAccessException(
                "Invalid or expired password reset token.");
        }

        var providedHash = Convert.FromHexString(
            HashResetToken(request.Token));

        var storedHash = Convert.FromHexString(
            user.PasswordResetTokenHash);

        if (!CryptographicOperations.FixedTimeEquals(
            providedHash,
            storedHash))
        {
            throw new UnauthorizedAccessException(
                "Invalid or expired password reset token.");
        }

        user.PasswordHash = _passwordHasher.HashPassword(
            user,
            request.NewPassword);

        // Token can only be used once.
        user.PasswordResetTokenHash = null;
        user.PasswordResetTokenExpiresAt = null;

        await _context.SaveChangesAsync();
    }

    // GET PROFILE
    public async Task<UserProfileResponse> GetProfileAsync(int userId)
    {
        var user = await _context.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == userId);

        if (user == null)
            throw new KeyNotFoundException("User not found.");

        return MapToProfileResponse(user);
    }

    // UPDATE PROFILE
    public async Task<UserProfileResponse> UpdateProfileAsync(
        int userId,
        UpdateProfileRequest request)
    {
        var user = await _context.Users
            .FirstOrDefaultAsync(u => u.Id == userId);

        if (user == null)
            throw new KeyNotFoundException("User not found.");

        user.FullName = request.FullName.Trim();
        user.Phone = string.IsNullOrWhiteSpace(request.Phone)
            ? null
            : request.Phone.Trim();
        user.Governorate = string.IsNullOrWhiteSpace(request.Governorate)
            ? null
            : request.Governorate.Trim();

        await _context.SaveChangesAsync();

        return MapToProfileResponse(user);
    }

    private static UserProfileResponse MapToProfileResponse(User user)
    {
        return new UserProfileResponse
        {
            UserId = user.Id,
            FullName = user.FullName,
            Email = user.Email,
            Phone = user.Phone,
            Governorate = user.Governorate,
            AvatarUrl = user.AvatarUrl,
            IsVerified = user.IsVerified,
            CreatedAt = user.CreatedAt
        };
    }

    // GENERATE RESET TOKEN
    private static string GenerateResetToken()
    {
        var bytes = RandomNumberGenerator.GetBytes(32);

        return Convert.ToBase64String(bytes)
            .Replace("+", "-")
            .Replace("/", "_")
            .TrimEnd('=');
    }

    // HASH RESET TOKEN
    private static string HashResetToken(string token)
    {
        var hash = SHA256.HashData(
            Encoding.UTF8.GetBytes(token));

        return Convert.ToHexString(hash);
    }

    // GENERATE JWT
    private AuthResponse GenerateAuthResponse(User user)
    {
        var key = _configuration["Jwt:Key"]
            ?? throw new InvalidOperationException(
                "JWT Key is missing.");

        var issuer = _configuration["Jwt:Issuer"];
        var audience = _configuration["Jwt:Audience"];

        var duration = int.Parse(
            _configuration["Jwt:DurationInMinutes"] ?? "60");

        var expiresAt = DateTime.UtcNow.AddMinutes(duration);

        var claims = new[]
        {
            new Claim(
                ClaimTypes.NameIdentifier,
                user.Id.ToString()),

            new Claim(
                ClaimTypes.Name,
                user.FullName),

            new Claim(
                ClaimTypes.Email,
                user.Email)
        };

        var signingKey = new SymmetricSecurityKey(
            Encoding.UTF8.GetBytes(key));

        var credentials = new SigningCredentials(
            signingKey,
            SecurityAlgorithms.HmacSha256);

        var token = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: claims,
            expires: expiresAt,
            signingCredentials: credentials);

        return new AuthResponse
        {
            AccessToken = new JwtSecurityTokenHandler()
                .WriteToken(token),

            ExpiresAt = expiresAt,
            UserId = user.Id,
            FullName = user.FullName,
            Email = user.Email
        };
    }
}