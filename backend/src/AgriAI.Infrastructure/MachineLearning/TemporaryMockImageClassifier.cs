using AgriAI.Application.Interfaces;
using AgriAI.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace AgriAI.Infrastructure.MachineLearning;

/// <summary>
/// Temporary mock classifier used until the trained ONNX model (.onnx) is delivered
/// and integrated via ONNX Runtime. References only valid seeded diseases in the database.
/// </summary>
public class TemporaryMockImageClassifier : IImageClassifier
{
    private readonly AppDbContext _context;

    public TemporaryMockImageClassifier(AppDbContext context)
    {
        _context = context;
    }

    public async Task<ClassificationResult> ClassifyAsync(
        Stream imageStream,
        int cropId,
        CancellationToken cancellationToken = default)
    {
        var diseaseIds = await _context.Diseases
            .AsNoTracking()
            .Where(d => d.CropId == cropId)
            .OrderBy(d => d.Id)
            .Select(d => d.Id)
            .Take(3)
            .ToListAsync(cancellationToken);

        if (diseaseIds.Count == 0)
        {
            throw new InvalidOperationException(
                $"No diseases are configured in the database for cropId {cropId}.");
        }

        double[] mockConfidences = diseaseIds.Count switch
        {
            1 => [0.90],
            2 => [0.85, 0.15],
            _ => [0.82, 0.12, 0.06]
        };

        var predictions = diseaseIds
            .Select((diseaseId, index) => new ClassificationPrediction(
                DiseaseId: diseaseId,
                Confidence: mockConfidences[index],
                Rank: index + 1))
            .ToList();

        return new ClassificationResult(
            ModelVersion: "mock-v0",
            IsMock: true,
            Predictions: predictions);
    }
}
