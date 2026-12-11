using AgriAI.Application.Interfaces;
using AgriAI.Domain.Entities;
using AgriAI.Infrastructure.MachineLearning;
using AgriAI.Infrastructure.Persistence;
using AgriAI.Infrastructure.Services;
using AgriAI.Infrastructure.Storage;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace AgriAI.Infrastructure;

public static class DependencyInjection
{
    public static IServiceCollection AddInfrastructure(
        this IServiceCollection services, IConfiguration config)
    {
        var connectionString = config.GetConnectionString("Default")
                               ?? config.GetConnectionString("DefaultConnection")
                               ?? throw new InvalidOperationException(
                                   "Connection string 'Default' (or 'DefaultConnection') was not found.");

        services.AddDbContext<AppDbContext>(
            opt => opt.UseNpgsql(connectionString));

        // Authentication Services
        services.AddScoped<IAuthService, AuthService>();
        services.AddScoped<IPasswordHasher<User>, PasswordHasher<User>>();

        // Email Service
        services.AddScoped<IEmailService, SmtpEmailService>();

        // Storage & Machine Learning Services
        services.AddScoped<IImageStorageService, LocalImageStorageService>();
        services.AddScoped<IImageClassifier, TemporaryMockImageClassifier>();

        // Diagnosis Service
        services.AddScoped<IDiagnosisService, DiagnosisService>();

        return services;
    }
}