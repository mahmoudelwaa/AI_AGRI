using System.ComponentModel.DataAnnotations;

namespace AgriAI.Application.DTOs.Auth;

public class UpdateProfileRequest
{
    [Required]
    [StringLength(150, MinimumLength = 2)]
    public string FullName { get; set; } = string.Empty;

    [StringLength(20)]
    public string? Phone { get; set; }

    [StringLength(100)]
    public string? Governorate { get; set; }
}
