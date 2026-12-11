using AgriAI.Application.DTOs.Common;
using AgriAI.Application.DTOs.Diagnoses;
using AgriAI.Application.Interfaces;
using AgriAI.Domain.Entities;
using AgriAI.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;

namespace AgriAI.Infrastructure.Services;

public class DiagnosisService : IDiagnosisService
{
    private const int MaxPageSize = 50;

    private readonly AppDbContext _context;
    private readonly IImageStorageService _imageStorage;
    private readonly IImageClassifier _imageClassifier;
    private readonly double _confidenceThreshold;

    public DiagnosisService(
        AppDbContext context,
        IImageStorageService imageStorage,
        IImageClassifier imageClassifier,
        IConfiguration configuration)
    {
        _context = context;
        _imageStorage = imageStorage;
        _imageClassifier = imageClassifier;
        _confidenceThreshold = double.TryParse(
            configuration["Diagnosis:ConfidenceThreshold"],
            out var threshold)
            ? threshold
            : 0.7;
    }

    public async Task<DiagnosisResponse> CreateAsync(
        int userId,
        CreateDiagnosisCommand command,
        CancellationToken cancellationToken = default)
    {
        var crop = await _context.Crops
            .AsNoTracking()
            .Where(c => c.Id == command.CropId)
            .Select(c => new { c.Id, c.NameEn, c.NameAr })
            .FirstOrDefaultAsync(cancellationToken);

        if (crop is null)
        {
            throw new ArgumentException($"Crop with id {command.CropId} was not found.");
        }

        string? fieldName = null;
        if (command.FieldId.HasValue)
        {
            var field = await _context.Fields
                .AsNoTracking()
                .Where(f => f.Id == command.FieldId.Value && f.Farm.UserId == userId)
                .Select(f => new { f.Id, f.Name })
                .FirstOrDefaultAsync(cancellationToken);

            if (field is null)
            {
                throw new ArgumentException(
                    $"Field with id {command.FieldId.Value} was not found for the current user.");
            }

            fieldName = field.Name;
        }

        var storedImage = await _imageStorage.SaveAsync(
            command.ImageStream,
            command.FileName,
            cancellationToken);

        try
        {
            if (command.ImageStream.CanSeek)
            {
                command.ImageStream.Position = 0;
            }

            var classification = await _imageClassifier.ClassifyAsync(
                command.ImageStream,
                command.CropId,
                cancellationToken);

            var topPrediction = classification.Predictions
                .OrderBy(p => p.Rank)
                .FirstOrDefault()
                ?? throw new InvalidOperationException("Classifier returned no predictions.");

            var diagnosis = new Diagnosis
            {
                UserId = userId,
                CropId = command.CropId,
                DiseaseId = topPrediction.DiseaseId,
                FieldId = command.FieldId,
                Confidence = topPrediction.Confidence,
                ImagePath = storedImage.RelativePath,
                ImageFileName = command.FileName,
                ImageSizeBytes = storedImage.SizeBytes,
                ModelVersion = classification.ModelVersion,
                Latitude = command.Latitude,
                Longitude = command.Longitude,
                DiagnosedAt = DateTime.UtcNow,
                Predictions = classification.Predictions
                    .OrderBy(p => p.Rank)
                    .Select(p => new DiagnosisPrediction
                    {
                        DiseaseId = p.DiseaseId,
                        Confidence = p.Confidence,
                        Rank = p.Rank
                    })
                    .ToList()
            };

            _context.Diagnoses.Add(diagnosis);
            await _context.SaveChangesAsync(cancellationToken);

            var predictedDiseaseIds = classification.Predictions
                .Select(p => p.DiseaseId)
                .Distinct()
                .ToList();

            var diseasesById = await _context.Diseases
                .AsNoTracking()
                .Where(d => predictedDiseaseIds.Contains(d.Id))
                .ToDictionaryAsync(
                    d => d.Id,
                    d => new { d.NameEn, d.NameAr, d.IsHealthy },
                    cancellationToken);

            var topDisease = diseasesById[diagnosis.DiseaseId];

            return new DiagnosisResponse
            {
                Id = diagnosis.Id,
                CropId = crop.Id,
                CropNameEn = crop.NameEn,
                CropNameAr = crop.NameAr,
                FieldId = diagnosis.FieldId,
                FieldName = fieldName,
                Status = GetStatus(diagnosis.Confidence),
                DiseaseId = diagnosis.DiseaseId,
                DiseaseNameEn = topDisease.NameEn,
                DiseaseNameAr = topDisease.NameAr,
                IsHealthy = topDisease.IsHealthy,
                Confidence = diagnosis.Confidence,
                ImageUrl = diagnosis.ImagePath,
                ImageFileName = diagnosis.ImageFileName,
                ImageSizeBytes = diagnosis.ImageSizeBytes,
                ModelVersion = diagnosis.ModelVersion,
                IsMockPrediction = classification.IsMock,
                Latitude = diagnosis.Latitude,
                Longitude = diagnosis.Longitude,
                DiagnosedAt = diagnosis.DiagnosedAt,
                Predictions = diagnosis.Predictions
                    .OrderBy(p => p.Rank)
                    .Select(p =>
                    {
                        var info = diseasesById[p.DiseaseId];
                        return new DiagnosisPredictionDto
                        {
                            DiseaseId = p.DiseaseId,
                            NameEn = info.NameEn,
                            NameAr = info.NameAr,
                            IsHealthy = info.IsHealthy,
                            Confidence = p.Confidence,
                            Rank = p.Rank
                        };
                    })
                    .ToList()
            };
        }
        catch
        {
            await _imageStorage.DeleteAsync(storedImage.RelativePath, CancellationToken.None);
            throw;
        }
    }

    public async Task<PagedResult<DiagnosisListItemDto>> GetHistoryAsync(
        int userId,
        DiagnosisHistoryQuery query,
        CancellationToken cancellationToken = default)
    {
        if (query.From.HasValue && query.To.HasValue && query.From.Value > query.To.Value)
        {
            throw new ArgumentException("'from' date cannot be later than 'to' date.");
        }

        var page = Math.Max(1, query.Page);
        var pageSize = Math.Clamp(query.PageSize, 1, MaxPageSize);

        var baseQuery = _context.Diagnoses
            .AsNoTracking()
            .Where(d => d.UserId == userId);

        if (query.CropId.HasValue)
        {
            baseQuery = baseQuery.Where(d => d.CropId == query.CropId.Value);
        }

        if (query.FieldId.HasValue)
        {
            baseQuery = baseQuery.Where(d => d.FieldId == query.FieldId.Value);
        }

        if (query.From.HasValue)
        {
            var fromUtc = EnsureUtc(query.From.Value);
            baseQuery = baseQuery.Where(d => d.DiagnosedAt >= fromUtc);
        }

        if (query.To.HasValue)
        {
            var toUtc = EnsureUtc(query.To.Value);
            baseQuery = baseQuery.Where(d => d.DiagnosedAt <= toUtc);
        }

        var totalCount = await baseQuery.CountAsync(cancellationToken);
        var threshold = _confidenceThreshold;

        var items = await baseQuery
            .OrderByDescending(d => d.DiagnosedAt)
            .ThenByDescending(d => d.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(d => new DiagnosisListItemDto
            {
                Id = d.Id,
                CropId = d.CropId,
                CropNameEn = d.Crop.NameEn,
                CropNameAr = d.Crop.NameAr,
                FieldId = d.FieldId,
                FieldName = d.Field != null ? d.Field.Name : null,
                DiseaseId = d.DiseaseId,
                DiseaseNameEn = d.Disease.NameEn,
                DiseaseNameAr = d.Disease.NameAr,
                IsHealthy = d.Disease.IsHealthy,
                Confidence = d.Confidence,
                Status = d.Confidence >= threshold ? "ok" : "uncertain",
                ImageUrl = d.ImagePath,
                ModelVersion = d.ModelVersion,
                DiagnosedAt = d.DiagnosedAt
            })
            .ToListAsync(cancellationToken);

        return new PagedResult<DiagnosisListItemDto>
        {
            Items = items,
            Page = page,
            PageSize = pageSize,
            TotalCount = totalCount,
            TotalPages = totalCount == 0
                ? 0
                : (int)Math.Ceiling(totalCount / (double)pageSize)
        };
    }

    public async Task<DiagnosisResponse?> GetByIdAsync(
        int userId,
        int diagnosisId,
        CancellationToken cancellationToken = default)
    {
        var threshold = _confidenceThreshold;

        return await _context.Diagnoses
            .AsNoTracking()
            .Where(d => d.Id == diagnosisId && d.UserId == userId)
            .Select(d => new DiagnosisResponse
            {
                Id = d.Id,
                CropId = d.CropId,
                CropNameEn = d.Crop.NameEn,
                CropNameAr = d.Crop.NameAr,
                FieldId = d.FieldId,
                FieldName = d.Field != null ? d.Field.Name : null,
                Status = d.Confidence >= threshold ? "ok" : "uncertain",
                DiseaseId = d.DiseaseId,
                DiseaseNameEn = d.Disease.NameEn,
                DiseaseNameAr = d.Disease.NameAr,
                IsHealthy = d.Disease.IsHealthy,
                Confidence = d.Confidence,
                ImageUrl = d.ImagePath,
                ImageFileName = d.ImageFileName,
                ImageSizeBytes = d.ImageSizeBytes,
                ModelVersion = d.ModelVersion,
                IsMockPrediction = d.ModelVersion != null && d.ModelVersion.StartsWith("mock-"),
                Latitude = d.Latitude,
                Longitude = d.Longitude,
                DiagnosedAt = d.DiagnosedAt,
                Predictions = d.Predictions
                    .OrderBy(p => p.Rank)
                    .Select(p => new DiagnosisPredictionDto
                    {
                        DiseaseId = p.DiseaseId,
                        NameEn = p.Disease.NameEn,
                        NameAr = p.Disease.NameAr,
                        IsHealthy = p.Disease.IsHealthy,
                        Confidence = p.Confidence,
                        Rank = p.Rank
                    })
                    .ToList()
            })
            .FirstOrDefaultAsync(cancellationToken);
    }

    private string GetStatus(double confidence) =>
        confidence >= _confidenceThreshold ? "ok" : "uncertain";

    private static DateTime EnsureUtc(DateTime value) =>
        value.Kind switch
        {
            DateTimeKind.Utc => value,
            DateTimeKind.Local => value.ToUniversalTime(),
            _ => DateTime.SpecifyKind(value, DateTimeKind.Utc)
        };
}
