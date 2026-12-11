namespace AgriAI.Application.Interfaces;

public record ClassificationPrediction(
    int DiseaseId,
    double Confidence,
    int Rank);

public record ClassificationResult(
    string ModelVersion,
    bool IsMock,
    IReadOnlyList<ClassificationPrediction> Predictions);

public interface IImageClassifier
{
    Task<ClassificationResult> ClassifyAsync(
        Stream imageStream,
        int cropId,
        CancellationToken cancellationToken = default);
}
