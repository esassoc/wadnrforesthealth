using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using WADNR.API.Services;
using WADNR.API.Services.Authorization;
using WADNR.EFModels.Entities;
using NetTopologySuite.Features;
using WADNR.Models.DataTransferObjects;
using WADNR.Models.DataTransferObjects.GisBulkImport;

namespace WADNR.API.Controllers;

[ApiController]
[Route("gis-bulk-import")]
public class GisBulkImportController(
    WADNRDbContext dbContext,
    ILogger<GisBulkImportController> logger,
    IOptions<WADNRConfiguration> configuration,
    GDALAPIService gdalApiService = null)
    : SitkaController<GisBulkImportController>(dbContext, logger, configuration)
{
    [HttpGet("source-organizations")]
    [GisBulkImportFeature]
    public async Task<ActionResult<List<GisUploadSourceOrganizationSummary>>> ListSourceOrganizations()
    {
        var sourceOrgs = await GisBulkImports.ListSourceOrganizationsAsync(DbContext);
        return Ok(sourceOrgs);
    }

    [HttpPost("attempts")]
    [GisBulkImportFeature]
    public async Task<ActionResult<GisUploadAttemptDetail>> CreateAttempt([FromBody] GisUploadAttemptCreateRequest request)
    {
        var detail = await GisBulkImports.CreateAttemptAsync(DbContext, request.GisUploadSourceOrganizationID, CallingUser.PersonID);
        return CreatedAtAction(nameof(GetAttempt), new { gisUploadAttemptID = detail.GisUploadAttemptID }, detail);
    }

    [HttpGet("attempts/{gisUploadAttemptID}")]
    [GisBulkImportFeature]
    public async Task<ActionResult<GisUploadAttemptDetail>> GetAttempt([FromRoute] int gisUploadAttemptID)
    {
        var detail = await GisBulkImports.GetAttemptDetailAsync(DbContext, gisUploadAttemptID);
        if (detail == null)
        {
            return NotFound();
        }
        return Ok(detail);
    }

    [HttpPost("attempts/{gisUploadAttemptID}/upload")]
    [GisBulkImportFeature]
    [RequestSizeLimit(500_000_000)]
    [RequestFormLimits(MultipartBodyLengthLimit = 500_000_000)]
    public async Task<ActionResult<GisUploadAttemptDetail>> UploadFile([FromRoute] int gisUploadAttemptID, IFormFile file)
    {
        if (gdalApiService == null)
        {
            return StatusCode(503, new { ErrorMessage = "GDB import is not configured on this server." });
        }

        if (file == null || file.Length == 0)
        {
            return BadRequest(new { ErrorMessage = "A file is required." });
        }

        if (!file.FileName.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
        {
            return BadRequest(new { ErrorMessage = "File must be a .zip archive." });
        }

        // Determine file type and get feature classes
        List<GdbFeatureClassPreview> featureClasses;
        try
        {
            featureClasses = await gdalApiService.OgrInfoGdbToFeatureClassInfo(file);
        }
        catch
        {
            featureClasses = new List<GdbFeatureClassPreview>();
        }

        if (featureClasses.Count == 0)
        {
            // Try shapefile format
            featureClasses = await gdalApiService.OgrInfoShpToFeatureClassInfo(file);
        }

        if (featureClasses.Count == 0)
        {
            return BadRequest(new { ErrorMessage = "No feature classes found in the uploaded file." });
        }

        // Convert the layer to import to GeoJSON and process
        var layer = SelectLayerToImport(featureClasses);
        string geoJson;
        try
        {
            geoJson = await gdalApiService.Ogr2OgrGdbLayerToGeoJson(file, layer.FeatureClassName);
        }
        catch
        {
            // Try shapefile format
            geoJson = await gdalApiService.Ogr2OgrShpLayerToGeoJson(file, layer.FeatureClassName);
        }

        await GisBulkImports.UploadAndProcessFileAsync(DbContext, gisUploadAttemptID, geoJson, allowPoints: true);

        var detail = await GisBulkImports.GetAttemptDetailAsync(DbContext, gisUploadAttemptID);
        if (detail.FeatureCount == 0)
        {
            return BadRequest(new { ErrorMessage = $"No polygon or point features were found in layer \"{layer.FeatureClassName}\", so there is nothing to import." });
        }
        return Ok(detail);
    }

    /// <summary>
    /// Picks the one layer an upload imports: the first non-empty polygon layer, else the first non-empty
    /// layer that is points or may hold either, else the first layer. Polygons come first so an incidental
    /// point layer in a polygon GDB isn't imported in their place. FeatureType is ogrinfo's name for the
    /// layer's geometry type: "Multi Polygon", "Multi Surface" (curved polygons), "3D Point", or
    /// "Unknown (any)" / "Geometry Collection" when it doesn't say what the layer holds.
    /// </summary>
    internal static GdbFeatureClassPreview SelectLayerToImport(List<GdbFeatureClassPreview> featureClasses)
    {
        GdbFeatureClassPreview FirstNonEmpty(params string[] geometryTypes) => featureClasses.Find(x =>
            x.FeatureCount > 0 && Array.Exists(geometryTypes, t => x.FeatureType.Contains(t, StringComparison.OrdinalIgnoreCase)));

        return FirstNonEmpty("Polygon", "Surface") ?? FirstNonEmpty("Point", "Unknown", "Collection") ?? featureClasses[0];
    }

    [HttpGet("attempts/{gisUploadAttemptID}/features")]
    [GisBulkImportFeature]
    public async Task<ActionResult<List<GisFeatureGridRow>>> GetFeatures([FromRoute] int gisUploadAttemptID)
    {
        var features = await GisBulkImports.GetFeaturesAsGridRowAsync(DbContext, gisUploadAttemptID);
        return Ok(features);
    }

    [HttpGet("attempts/{gisUploadAttemptID}/features-geojson")]
    [GisBulkImportFeature]
    public async Task<ActionResult<FeatureCollection>> GetFeaturesGeoJson([FromRoute] int gisUploadAttemptID)
    {
        var featureCollection = await GisBulkImports.GetFeaturesAsFeatureCollectionAsync(DbContext, gisUploadAttemptID);
        return Ok(featureCollection);
    }

    [HttpGet("attempts/{gisUploadAttemptID}/metadata-attributes")]
    [GisBulkImportFeature]
    public async Task<ActionResult<List<GisMetadataAttributeItem>>> GetMetadataAttributes([FromRoute] int gisUploadAttemptID)
    {
        var attributes = await GisBulkImports.GetMetadataAttributesAsync(DbContext, gisUploadAttemptID);
        return Ok(attributes);
    }

    [HttpGet("attempts/{gisUploadAttemptID}/default-mappings")]
    [GisBulkImportFeature]
    public async Task<ActionResult<GisMetadataMappingDefaults>> GetDefaultMappings([FromRoute] int gisUploadAttemptID)
    {
        var defaults = await GisBulkImports.GetDefaultMappingsAsync(DbContext, gisUploadAttemptID);
        return Ok(defaults);
    }

    [HttpPost("attempts/{gisUploadAttemptID}/import")]
    [GisBulkImportFeature]
    public async Task<ActionResult<GisBulkImportResult>> ImportProjects([FromRoute] int gisUploadAttemptID, [FromBody] GisBulkImportRequest request)
    {
        try
        {
            var result = await GisBulkImports.ImportProjectsAsync(DbContext, gisUploadAttemptID, request);

            // A partially successful import returns 200 with warnings, so without this the failure is
            // visible to the user but invisible in Datadog — the only trace is a bare EF
            // "Failed executing DbCommand" entry with no attempt ID on it.
            // Error level only when something failed: most warnings just describe what the import did.
            if (result.Warnings?.Count > 0)
            {
                Logger.Log(result.TreatmentImportFailed ? LogLevel.Error : LogLevel.Information,
                    "Bulk import for GisUploadAttemptID {GisUploadAttemptID} completed with {WarningCount} warning(s): {Warnings}",
                    gisUploadAttemptID, result.Warnings.Count, string.Join(" | ", result.Warnings));
            }

            return Ok(result);
        }
        catch (Exception ex)
        {
            // Log full detail server-side (also forwarded to Datadog); return a controlled,
            // non-leaking message so the client shows something actionable instead of a bare 500.
            Logger.LogError(ex, "Bulk import failed for GisUploadAttemptID {GisUploadAttemptID}", gisUploadAttemptID);
            return StatusCode(500, new { ErrorMessage = "The import failed while processing the uploaded data. The issue has been logged. Please try again, and contact support if the problem persists." });
        }
    }
}
