using AgriAI.Application.DTOs.Common;
using AgriAI.Application.DTOs.Diagnoses;

namespace AgriAI.Application.Interfaces;

public interface IDiagnosisService
{
    Task<DiagnosisResponse> CreateAsync(
        int userId,
        CreateDiagnosisCommand command,
        CancellationToken cancellationToken = default);

    Task<PagedResult<DiagnosisListItemDto>> GetHistoryAsync(
        int userId,
        DiagnosisHistoryQuery query,
        CancellationToken cancellationToken = default);

    Task<DiagnosisResponse?> GetByIdAsync(
        int userId,
        int diagnosisId,
        CancellationToken cancellationToken = default);
}
