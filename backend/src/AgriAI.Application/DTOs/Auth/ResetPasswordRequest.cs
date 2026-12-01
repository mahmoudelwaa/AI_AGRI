using System.ComponentModel.DataAnnotations;

namespace AgriAI.Application.DTOs.Auth;

public class ResetPasswordRequest
{
    [Required]
    [EmailAddress]
    [StringLength(256)]
    public string Email { get; set; } = string.Empty;

    [Required]
    [RegularExpression(
        @"^[A-Za-z0-9_-]{43}$",
        ErrorMessage = "Invalid reset token format.")]
    public string Token { get; set; } = string.Empty;

    [Required]
    [StringLength(128, MinimumLength = 8)]
    [RegularExpression(
        @"^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).+$",
        ErrorMessage = "Password must contain uppercase, lowercase, number and special character.")]
    public string NewPassword { get; set; } = string.Empty;
}