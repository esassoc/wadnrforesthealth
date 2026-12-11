using Microsoft.EntityFrameworkCore;
using WADNR.Models.DataTransferObjects;
using WADNR.Models.DataTransferObjects.FundSource;
using WADNR.Models.DataTransferObjects.FundSourceAllocation;
using WADNR.Common;

namespace WADNR.EFModels.Entities;

public static class FundSources
{
    public static async Task<List<FundSourceApiJson>> ListAsApiJsonAsync(WADNRDbContext dbContext)
    {
        var items = await dbContext.FundSources
            .AsNoTracking()
            .Select(FundSourceProjections.AsApiJson)
            .OrderBy(x => x.FundSourceNumber)
            .ToListAsync();

        // Resolve FundSourceStatus name from static lookup
        foreach (var item in items)
        {
            if (FundSourceStatus.AllLookupDictionary.TryGetValue(item.FundSourceStatusID, out var status))
            {
                item.FundSourceStatusTypeName = status.FundSourceStatusName;
            }
        }

        return items;
    }

    public static List<FundSourceStatusApiJson> ListStatusesAsApiJson()
    {
        return FundSourceStatus.All
            .Select(x => new FundSourceStatusApiJson
            {
                FundSourceStatusID = x.FundSourceStatusID,
                FundSourceStatusName = x.FundSourceStatusName
            })
            .ToList();
    }

    public static async Task<List<FundSourceGridRow>> ListAsGridRowAsync(WADNRDbContext dbContext)
    {
        var entities = await dbContext.FundSources
            .AsNoTracking()
            .OrderByDescending(x => x.FundSourceNumber)
            .Select(FundSourceProjections.AsGridRow)
            .ToListAsync();
        return entities;
    }

    public static async Task<FundSourceDetail?> GetByIDAsDetailAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        var entity = await dbContext.FundSources
            .AsNoTracking()
            .Where(x => x.FundSourceID == fundSourceID)
            .Select(FundSourceProjections.AsDetail)
            .SingleOrDefaultAsync();
        return entity;
    }

    public static async Task<FundSourceDetail?> CreateAsync(WADNRDbContext dbContext, FundSourceUpsertRequest dto)
    {
        var entity = new FundSource
        {
            FundSourceName = dto.FundSourceName,
            FundSourceNumber = dto.FundSourceNumber,
            StartDate = dto.StartDate,
            EndDate = dto.EndDate,
            ConditionsAndRequirements = dto.ConditionsAndRequirements,
            ComplianceNotes = dto.ComplianceNotes,
            CFDANumber = dto.CFDANumber,
            FundSourceTypeID = dto.FundSourceTypeID,
            ShortName = dto.ShortName,
            FundSourceStatusID = dto.FundSourceStatusID,
            OrganizationID = dto.OrganizationID,
            TotalAwardAmount = dto.TotalAwardAmount
        };
        dbContext.FundSources.Add(entity);
        await dbContext.SaveChangesAsync();
        return await GetByIDAsDetailAsync(dbContext, entity.FundSourceID);
    }

    public static async Task<FundSourceDetail?> UpdateAsync(WADNRDbContext dbContext, int fundSourceID, FundSourceUpsertRequest dto)
    {
        var entity = await dbContext.FundSources
            .FirstAsync(x => x.FundSourceID == fundSourceID);

        entity.FundSourceName = dto.FundSourceName;
        entity.FundSourceNumber = dto.FundSourceNumber;
        entity.StartDate = dto.StartDate;
        entity.EndDate = dto.EndDate;
        entity.ConditionsAndRequirements = dto.ConditionsAndRequirements;
        entity.ComplianceNotes = dto.ComplianceNotes;
        entity.CFDANumber = dto.CFDANumber;
        entity.FundSourceTypeID = dto.FundSourceTypeID;
        entity.ShortName = dto.ShortName;
        entity.FundSourceStatusID = dto.FundSourceStatusID;
        entity.OrganizationID = dto.OrganizationID;
        entity.TotalAwardAmount = dto.TotalAwardAmount;

        await dbContext.SaveChangesAsync();
        return await GetByIDAsDetailAsync(dbContext, entity.FundSourceID);
    }

    public static async Task<FundSourceDetail?> UpdateAboutAsync(WADNRDbContext dbContext, int fundSourceID, string? aboutThisFundSource)
    {
        var entity = await dbContext.FundSources
            .FirstOrDefaultAsync(x => x.FundSourceID == fundSourceID);
        if (entity == null)
        {
            return null;
        }

        entity.AboutThisFundSource = string.IsNullOrWhiteSpace(aboutThisFundSource) ? null : RichTextSanitizer.Sanitize(aboutThisFundSource);
        await dbContext.SaveChangesAsync();
        return await GetByIDAsDetailAsync(dbContext, fundSourceID);
    }

    /// <summary>
    /// Builds a GeoJSON FeatureCollection of the mapped point locations for all projects
    /// associated with this fund source (via its allocations' funding requests), filtered
    /// to those the calling user is allowed to see (anonymous sees only public projects).
    /// </summary>
    public static async Task<NetTopologySuite.Features.FeatureCollection> MapProjectsFeatureCollectionForUserAsync(WADNRDbContext dbContext, int fundSourceID, PersonDetail? callingUser)
    {
        var visibleProjects = ProjectVisibility.ApplyVisibilityFilter(dbContext.Projects, callingUser);
        var query = visibleProjects
            .Where(p => p.ProjectFundSourceAllocationRequests
                .Any(r => r.FundSourceAllocation.FundSourceID == fundSourceID));
        return await Projects.MapProjectFeatureCollection(query);
    }

    public static async Task<bool> DeleteAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        // Delete all allocations and their children first
        var allocationIDs = await dbContext.FundSourceAllocations
            .Where(x => x.FundSourceID == fundSourceID)
            .Select(x => x.FundSourceAllocationID)
            .ToListAsync();
        foreach (var allocationID in allocationIDs)
        {
            await FundSourceAllocations.DeleteAsync(dbContext, allocationID);
        }

        // Delete fund source's own children
        await dbContext.FundSourceNoteInternals
            .Where(x => x.FundSourceID == fundSourceID)
            .ExecuteDeleteAsync();
        await dbContext.FundSourceNotes
            .Where(x => x.FundSourceID == fundSourceID)
            .ExecuteDeleteAsync();
        await dbContext.FundSourceFileResources
            .Where(x => x.FundSourceID == fundSourceID)
            .ExecuteDeleteAsync();
        await dbContext.FundSourceExternalLinks
            .Where(x => x.FundSourceID == fundSourceID)
            .ExecuteDeleteAsync();

        var deletedCount = await dbContext.FundSources
            .Where(x => x.FundSourceID == fundSourceID)
            .ExecuteDeleteAsync();
        return deletedCount > 0;
    }

    public static async Task<List<FundSourceAllocationGridRow>> ListAllocationsAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        return await FundSourceAllocations.ListForFundSourceAsGridRowAsync(dbContext, fundSourceID);
    }

    public static async Task<List<FundSourceProjectGridRow>> ListProjectsForUserAsync(WADNRDbContext dbContext, int fundSourceID, PersonDetail? callingUser)
    {
        var visibleProjects = ProjectVisibility.ApplyVisibilityFilter(dbContext.Projects, callingUser);
        return await dbContext.ProjectFundSourceAllocationRequests
            .AsNoTracking()
            .Where(x => x.FundSourceAllocation.FundSourceID == fundSourceID)
            .Where(x => visibleProjects.Any(p => p.ProjectID == x.ProjectID))
            .OrderBy(x => x.Project.ProjectName)
            .Select(x => new FundSourceProjectGridRow
            {
                FundSourceAllocationID = x.FundSourceAllocationID,
                FundSourceAllocationName = x.FundSourceAllocation.FundSourceAllocationName,
                ProjectID = x.ProjectID,
                ProjectName = x.Project.ProjectName ?? string.Empty,
                FhtProjectNumber = x.Project.FhtProjectNumber,
                ProjectStageName = x.Project.ProjectStage != null ? x.Project.ProjectStage.ProjectStageDisplayName : null,
                LeadImplementer = x.Project.ProjectOrganizations
                    .Where(po => po.RelationshipType.IsPrimaryContact)
                    .Select(po => new OrganizationLookupItem
                    {
                        OrganizationID = po.Organization.OrganizationID,
                        OrganizationName = po.Organization.DisplayName
                    })
                    .SingleOrDefault(),
                ProjectType = new ProjectTypeLookupItem
                {
                    ProjectTypeID = x.Project.ProjectType.ProjectTypeID,
                    ProjectTypeName = x.Project.ProjectType.ProjectTypeName
                },
                Counties = x.Project.ProjectCounties
                    .Select(pc => new CountyLookupItem
                    {
                        CountyID = pc.County.CountyID,
                        CountyName = pc.County.CountyName
                    }).ToList(),
                PriorityLandscapes = x.Project.ProjectPriorityLandscapes
                    .Select(ppl => new PriorityLandscapeLookupItem
                    {
                        PriorityLandscapeID = ppl.PriorityLandscape.PriorityLandscapeID,
                        PriorityLandscapeName = ppl.PriorityLandscape.PriorityLandscapeName
                    }).ToList(),
                // ProjectLocationPoint is stored in WGS84 (SRID 4326): X = Longitude, Y = Latitude.
                Latitude = x.Project.ProjectLocationPoint != null ? x.Project.ProjectLocationPoint.Coordinate.Y : (double?)null,
                Longitude = x.Project.ProjectLocationPoint != null ? x.Project.ProjectLocationPoint.Coordinate.X : (double?)null
            })
            .ToListAsync();
    }

    public static async Task<List<FundSourceFileResourceGridRow>> ListFilesAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        return await dbContext.FundSourceFileResources
            .AsNoTracking()
            .Where(x => x.FundSourceID == fundSourceID)
            .OrderBy(x => x.DisplayName)
            .Select(x => new FundSourceFileResourceGridRow
            {
                FundSourceFileResourceID = x.FundSourceFileResourceID,
                FileResourceID = x.FileResourceID,
                FileResourceGUID = x.FileResource.FileResourceGUID,
                DisplayName = x.DisplayName,
                Description = x.Description,
                OriginalBaseFilename = x.FileResource.OriginalBaseFilename,
                FileResourceMimeTypeName = x.FileResource.FileResourceMimeType.FileResourceMimeTypeDisplayName,
                CreateDate = x.FileResource.CreateDate
            })
            .ToListAsync();
    }

    public static async Task<List<FundSourceNoteGridRow>> ListNotesAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        return await dbContext.FundSourceNotes
            .AsNoTracking()
            .Where(x => x.FundSourceID == fundSourceID)
            .OrderByDescending(x => x.CreatedDate)
            .Select(x => new FundSourceNoteGridRow
            {
                FundSourceNoteID = x.FundSourceNoteID,
                Note = x.FundSourceNoteText ?? string.Empty,
                CreatedByPersonName = x.CreatedByPerson.FirstName + " " + x.CreatedByPerson.LastName,
                CreateDate = x.CreatedDate,
                UpdatedByPersonName = x.LastUpdatedByPerson != null ? x.LastUpdatedByPerson.FirstName + " " + x.LastUpdatedByPerson.LastName : null,
                UpdateDate = x.LastUpdatedDate
            })
            .ToListAsync();
    }

    public static async Task<List<FundSourceExcelRow>> ListAsExcelRowAsync(WADNRDbContext dbContext)
    {
        return await dbContext.FundSources
            .AsNoTracking()
            .OrderByDescending(x => x.FundSourceNumber)
            .Select(FundSourceProjections.AsExcelRow)
            .ToListAsync();
    }

    public static async Task<List<FundSourceLookupItem>> ListAsLookupItemAsync(WADNRDbContext dbContext)
    {
        return await dbContext.FundSources.AsNoTracking()
            .OrderBy(x => x.FundSourceNumber)
            .Select(FundSourceProjections.AsLookupItem)
            .ToListAsync();
    }

    public static async Task<FundSourceFileResource> CreateFileAsync(
        WADNRDbContext dbContext, int fundSourceID, int fileResourceID, string displayName, string? description)
    {
        var entity = new FundSourceFileResource
        {
            FundSourceID = fundSourceID,
            FileResourceID = fileResourceID,
            DisplayName = displayName,
            Description = description
        };

        dbContext.FundSourceFileResources.Add(entity);
        await dbContext.SaveChangesAsync();
        return entity;
    }

    public static async Task<List<FundSourceNoteInternalGridRow>> ListInternalNotesAsync(WADNRDbContext dbContext, int fundSourceID)
    {
        return await dbContext.FundSourceNoteInternals
            .AsNoTracking()
            .Where(x => x.FundSourceID == fundSourceID)
            .OrderByDescending(x => x.CreatedDate)
            .Select(x => new FundSourceNoteInternalGridRow
            {
                FundSourceNoteInternalID = x.FundSourceNoteInternalID,
                Note = x.FundSourceNoteText ?? string.Empty,
                CreatedByPersonName = x.CreatedByPerson.FirstName + " " + x.CreatedByPerson.LastName,
                CreateDate = x.CreatedDate,
                UpdatedByPersonName = x.LastUpdatedByPerson != null ? x.LastUpdatedByPerson.FirstName + " " + x.LastUpdatedByPerson.LastName : null,
                UpdateDate = x.LastUpdatedDate
            })
            .ToListAsync();
    }

    // File CRUD
    public static async Task UpdateFileAsync(WADNRDbContext dbContext,
        FundSourceFileResource entity, string displayName, string? description)
    {
        entity.DisplayName = displayName;
        entity.Description = description;
        await dbContext.SaveChangesAsync();
    }

    public static async Task DeleteFileAsync(WADNRDbContext dbContext, FundSourceFileResource entity)
    {
        dbContext.FundSourceFileResources.Remove(entity);
        await dbContext.SaveChangesAsync();
    }

    // Note CRUD
    public static async Task<FundSourceNote> CreateNoteAsync(WADNRDbContext dbContext, int fundSourceID, string note, int personID)
    {
        var entity = new FundSourceNote
        {
            FundSourceID = fundSourceID,
            FundSourceNoteText = note,
            CreatedByPersonID = personID,
            CreatedDate = DateTime.UtcNow
        };
        dbContext.FundSourceNotes.Add(entity);
        await dbContext.SaveChangesAsync();
        return entity;
    }

    public static async Task UpdateNoteAsync(WADNRDbContext dbContext, FundSourceNote entity, string note, int personID)
    {
        entity.FundSourceNoteText = note;
        entity.LastUpdatedByPersonID = personID;
        entity.LastUpdatedDate = DateTime.UtcNow;
        await dbContext.SaveChangesAsync();
    }

    public static async Task DeleteNoteAsync(WADNRDbContext dbContext, FundSourceNote entity)
    {
        dbContext.FundSourceNotes.Remove(entity);
        await dbContext.SaveChangesAsync();
    }

    // Internal Note CRUD
    public static async Task<FundSourceNoteInternal> CreateNoteInternalAsync(WADNRDbContext dbContext, int fundSourceID, string note, int personID)
    {
        var entity = new FundSourceNoteInternal
        {
            FundSourceID = fundSourceID,
            FundSourceNoteText = note,
            CreatedByPersonID = personID,
            CreatedDate = DateTime.UtcNow
        };
        dbContext.FundSourceNoteInternals.Add(entity);
        await dbContext.SaveChangesAsync();
        return entity;
    }

    public static async Task UpdateNoteInternalAsync(WADNRDbContext dbContext, FundSourceNoteInternal entity, string note, int personID)
    {
        entity.FundSourceNoteText = note;
        entity.LastUpdatedByPersonID = personID;
        entity.LastUpdatedDate = DateTime.UtcNow;
        await dbContext.SaveChangesAsync();
    }

    public static async Task DeleteNoteInternalAsync(WADNRDbContext dbContext, FundSourceNoteInternal entity)
    {
        dbContext.FundSourceNoteInternals.Remove(entity);
        await dbContext.SaveChangesAsync();
    }
}
