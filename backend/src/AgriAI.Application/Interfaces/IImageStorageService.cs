namespace AgriAI.Application.Interfaces;

public record StoredImageResult(
    string RelativePath,
    string StoredFileName,
    long SizeBytes);

public interface IImageStorageService
{
    Task<StoredImageResult> SaveAsync(
        Stream imageStream,
        string originalFileName,
        CancellationToken cancellationToken = default);

    Task DeleteAsync(
        string relativePath,
        CancellationToken cancellationToken = default);
}
