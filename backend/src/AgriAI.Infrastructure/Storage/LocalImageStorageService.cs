using AgriAI.Application.Interfaces;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;

namespace AgriAI.Infrastructure.Storage;

public class LocalImageStorageService : IImageStorageService
{
    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg",
        ".jpeg",
        ".png",
        ".webp"
    };

    private readonly string _uploadsRoot;

    public LocalImageStorageService(
        IConfiguration configuration,
        IHostEnvironment environment)
    {
        var configuredPath = configuration["Storage:UploadsPath"] ?? "uploads";
        _uploadsRoot = Path.GetFullPath(
            Path.IsPathRooted(configuredPath)
                ? configuredPath
                : Path.Combine(environment.ContentRootPath, configuredPath));
    }

    public async Task<StoredImageResult> SaveAsync(
        Stream imageStream,
        string originalFileName,
        CancellationToken cancellationToken = default)
    {
        var extension = Path.GetExtension(originalFileName);
        if (string.IsNullOrWhiteSpace(extension) || !AllowedExtensions.Contains(extension))
        {
            throw new ArgumentException("Unsupported image file extension.");
        }

        Directory.CreateDirectory(_uploadsRoot);

        var storedFileName = $"{Guid.NewGuid():N}{extension.ToLowerInvariant()}";
        var targetPath = Path.GetFullPath(Path.Combine(_uploadsRoot, storedFileName));

        if (!targetPath.StartsWith(_uploadsRoot, StringComparison.OrdinalIgnoreCase))
        {
            throw new InvalidOperationException("Invalid storage path.");
        }

        if (imageStream.CanSeek)
        {
            imageStream.Position = 0;
        }

        await using var fileStream = new FileStream(
            targetPath,
            FileMode.CreateNew,
            FileAccess.Write,
            FileShare.None,
            bufferSize: 81920,
            useAsync: true);

        await imageStream.CopyToAsync(fileStream, cancellationToken);
        await fileStream.FlushAsync(cancellationToken);

        return new StoredImageResult(
            RelativePath: $"/uploads/{storedFileName}",
            StoredFileName: storedFileName,
            SizeBytes: fileStream.Length);
    }

    public Task DeleteAsync(
        string relativePath,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(relativePath))
        {
            return Task.CompletedTask;
        }

        var fileName = Path.GetFileName(relativePath);
        if (string.IsNullOrWhiteSpace(fileName))
        {
            return Task.CompletedTask;
        }

        var targetPath = Path.GetFullPath(Path.Combine(_uploadsRoot, fileName));
        if (targetPath.StartsWith(_uploadsRoot, StringComparison.OrdinalIgnoreCase) &&
            File.Exists(targetPath))
        {
            File.Delete(targetPath);
        }

        return Task.CompletedTask;
    }
}
