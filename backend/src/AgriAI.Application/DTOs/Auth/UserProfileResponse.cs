namespace AgriAI.Application.DTOs.Auth;

public class UserProfileResponse
{
    public int UserId { get; set; }

    public string FullName { get; set; } = string.Empty;

    public string Email { get; set; } = string.Empty;

    public string? Phone { get; set; }

    public string? Governorate { get; set; }

    public string? AvatarUrl { get; set; }

    public bool IsVerified { get; set; }

    public DateTime CreatedAt { get; set; }
}
