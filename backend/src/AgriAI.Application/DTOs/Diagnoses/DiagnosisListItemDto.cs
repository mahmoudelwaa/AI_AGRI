namespace AgriAI.Application.DTOs.Diagnoses;

public class DiagnosisListItemDto
{
    public int Id { get; set; }

    public int CropId { get; set; }

    public string CropNameEn { get; set; } = string.Empty;

    public string CropNameAr { get; set; } = string.Empty;

    public int? FieldId { get; set; }

    public string? FieldName { get; set; }

    public int DiseaseId { get; set; }

    public string DiseaseNameEn { get; set; } = string.Empty;

    public string DiseaseNameAr { get; set; } = string.Empty;

    public bool IsHealthy { get; set; }

    public double Confidence { get; set; }

    public string Status { get; set; } = string.Empty;

    public string ImageUrl { get; set; } = string.Empty;

    public string? ModelVersion { get; set; }

    public DateTime DiagnosedAt { get; set; }
}
