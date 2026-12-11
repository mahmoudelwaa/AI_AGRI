namespace AgriAI.Application.DTOs.Diagnoses;

public class DiagnosisHistoryQuery
{
    public int? CropId { get; set; }

    public int? FieldId { get; set; }

    public DateTime? From { get; set; }

    public DateTime? To { get; set; }

    public int Page { get; set; } = 1;

    public int PageSize { get; set; } = 20;
}
