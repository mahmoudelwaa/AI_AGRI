namespace AgriAI.Application.DTOs.Diagnoses;

public class DiagnosisPredictionDto
{
    public int DiseaseId { get; set; }

    public string NameEn { get; set; } = string.Empty;

    public string NameAr { get; set; } = string.Empty;

    public bool IsHealthy { get; set; }

    public double Confidence { get; set; }

    public int Rank { get; set; }
}
