using AgriAI.Application.DTOs.Diagnoses;
using AgriAI.Application.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.ComponentModel.DataAnnotations;
using System.Security.Claims;

namespace AgriAI.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class DiagnosesController : ControllerBase
{
    private const long MaxImageSizeBytes = 10 * 1024 * 1024; // 10 MB

    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg",
        ".jpeg",
        ".png",
        ".webp"
    };

    private static readonly HashSet<string> AllowedContentTypes = new(StringComparer.OrdinalIgnoreCase)
    {
        "image/jpeg",
        "image/jpg",
        "image/png",
        "image/webp"
    };

    private readonly IDiagnosisService _diagnosisService;

    public DiagnosesController(IDiagnosisService diagnosisService)
    {
        _diagnosisService = diagnosisService;
    }

    // POST: api/diagnoses
    [HttpPost]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(MaxImageSizeBytes)]
    public async Task<IActionResult> Create(
        [FromForm] CreateDiagnosisFormRequest request,
        CancellationToken cancellationToken)
    {
        if (!TryGetCurrentUserId(out var userId))
        {
            return Unauthorized();
        }

        if (request.Image is null || request.Image.Length == 0)
        {
            return BadRequest(new { message = "Image file is required." });
        }

        if (request.Image.Length > MaxImageSizeBytes)
        {
            return StatusCode(
                StatusCodes.Status413PayloadTooLarge,
                new { message = "Image file exceeds the maximum allowed size of 10 MB." });
        }

        var extension = Path.GetExtension(request.Image.FileName);
        if (string.IsNullOrWhiteSpace(extension) || !AllowedExtensions.Contains(extension))
        {
            return BadRequest(new
            {
                message = "Unsupported image extension. Allowed extensions: .jpg, .jpeg, .png, .webp."
            });
        }

        if (string.IsNullOrWhiteSpace(request.Image.ContentType) ||
            !AllowedContentTypes.Contains(request.Image.ContentType))
        {
            return BadRequest(new
            {
                message = "Unsupported image content type. Allowed types: image/jpeg, image/png, image/webp."
            });
        }

        await using var memoryStream = new MemoryStream();
        await request.Image.CopyToAsync(memoryStream, cancellationToken);

        if (!HasValidImageSignature(memoryStream, extension))
        {
            return BadRequest(new
            {
                message = "Invalid image file content."
            });
        }

        memoryStream.Position = 0;

        var command = new CreateDiagnosisCommand
        {
            CropId = request.CropId,
            FieldId = request.FieldId,
            Latitude = request.Latitude,
            Longitude = request.Longitude,
            ImageStream = memoryStream,
            FileName = Path.GetFileName(request.Image.FileName),
            ContentType = request.Image.ContentType,
            FileSizeBytes = request.Image.Length
        };

        try
        {
            var result = await _diagnosisService.CreateAsync(
                userId,
                command,
                cancellationToken);

            return CreatedAtAction(
                nameof(GetById),
                new { id = result.Id },
                result);
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    // GET: api/diagnoses
    [HttpGet]
    public async Task<IActionResult> GetHistory(
        [FromQuery] DiagnosisHistoryQuery query,
        CancellationToken cancellationToken)
    {
        if (!TryGetCurrentUserId(out var userId))
        {
            return Unauthorized();
        }

        try
        {
            var result = await _diagnosisService.GetHistoryAsync(
                userId,
                query,
                cancellationToken);

            return Ok(result);
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    // GET: api/diagnoses/{id}
    [HttpGet("{id:int}")]
    public async Task<IActionResult> GetById(
        int id,
        CancellationToken cancellationToken)
    {
        if (!TryGetCurrentUserId(out var userId))
        {
            return Unauthorized();
        }

        var diagnosis = await _diagnosisService.GetByIdAsync(
            userId,
            id,
            cancellationToken);

        return diagnosis is null
            ? NotFound(new { message = "Diagnosis not found." })
            : Ok(diagnosis);
    }

    private bool TryGetCurrentUserId(out int userId)
    {
        var rawUserId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(rawUserId, out userId);
    }

    private static bool HasValidImageSignature(Stream stream, string extension)
    {
        if (stream.Length < 12)
        {
            return false;
        }

        stream.Position = 0;
        Span<byte> header = stackalloc byte[12];
        var bytesRead = stream.Read(header);
        if (bytesRead < 12)
        {
            return false;
        }

        return extension.ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF,
            ".png" => header[0] == 0x89 && header[1] == 0x50 && header[2] == 0x4E && header[3] == 0x47
                      && header[4] == 0x0D && header[5] == 0x0A && header[6] == 0x1A && header[7] == 0x0A,
            ".webp" => header[0] == 0x52 && header[1] == 0x49 && header[2] == 0x46 && header[3] == 0x46
                       && header[8] == 0x57 && header[9] == 0x45 && header[10] == 0x42 && header[11] == 0x50,
            _ => false
        };
    }

    public class CreateDiagnosisFormRequest
    {
        [Required]
        public IFormFile? Image { get; set; }

        [Range(1, int.MaxValue)]
        public int CropId { get; set; }

        [Range(1, int.MaxValue)]
        public int? FieldId { get; set; }

        [Range(-90, 90)]
        public double? Latitude { get; set; }

        [Range(-180, 180)]
        public double? Longitude { get; set; }
    }
}
