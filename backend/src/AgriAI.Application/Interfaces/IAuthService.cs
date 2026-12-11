using AgriAI.Application.DTOs.Auth;

namespace AgriAI.Application.Interfaces;

public interface IAuthService
{
    Task<AuthResponse> RegisterAsync(RegisterRequest request);

    Task<AuthResponse> LoginAsync(LoginRequest request);

    Task ForgotPasswordAsync(ForgotPasswordRequest request);

    Task ResetPasswordAsync(ResetPasswordRequest request);

    Task<UserProfileResponse> GetProfileAsync(int userId);

    Task<UserProfileResponse> UpdateProfileAsync(int userId, UpdateProfileRequest request);
}