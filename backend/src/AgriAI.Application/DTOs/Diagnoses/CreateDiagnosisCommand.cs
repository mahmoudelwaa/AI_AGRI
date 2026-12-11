namespace AgriAI.Application.DTOs.Diagnoses;

public class CreateDiagnosisCommand
{
    public int CropId { get; set; }

    public int? FieldId { get; set; }

    public double? Latitude { get; set; }

    public double? Longitude { get; set; }

    public Stream ImageStream { get; set; } = Stream.Null;

    public string FileName { get; set; } = string.Empty;

    public string ContentType { get; set; } = string.Empty;

    public long FileSizeBytes { get; set; }
}
