namespace AgriAI.Application.DTOs.Diagnoses;

public class DiagnosisResponse
{
    public int Id { get; set; }

    public int CropId { get; set; }

    public string CropNameEn { get; set; } = string.Empty;

    public string CropNameAr { get; set; } = string.Empty;

    public int? FieldId { get; set; }

    public string? FieldName { get; set; }

    public string Status { get; set; } = string.Empty;

    public int DiseaseId { get; set; }

    public string DiseaseNameEn { get; set; } = string.Empty;

    public string DiseaseNameAr { get; set; } = string.Empty;

    public bool IsHealthy { get; set; }

    public double Confidence { get; set; }

    public string ImageUrl { get; set; } = string.Empty;

    public string? ImageFileName { get; set; }

    public long? ImageSizeBytes { get; set; }

    public string? ModelVersion { get; set; }

    public bool IsMockPrediction { get; set; }

    public double? Latitude { get; set; }

    public double? Longitude { get; set; }

    public DateTime DiagnosedAt { get; set; }

    public IReadOnlyList<DiagnosisPredictionDto> Predictions { get; set; } = Array.Empty<DiagnosisPredictionDto>();
}
