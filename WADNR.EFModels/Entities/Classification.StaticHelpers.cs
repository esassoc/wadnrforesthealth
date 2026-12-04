using Microsoft.EntityFrameworkCore;
using System.ComponentModel.DataAnnotations;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using WADNR.Models.DataTransferObjects;
using WADNR.Common;

namespace WADNR.EFModels.Entities;

public static class Classifications
{
    public static async Task<List<ClassificationGridRow>> ListAsGridRowAsync(WADNRDbContext dbContext)
        => await ClassificationProjections.AsGridRow(dbContext.Classifications.AsNoTracking())
            .OrderBy(x => x.ClassificationSortOrder).ThenBy(x => x.DisplayName)
            .ToListAsync();

    public static async Task<List<ClassificationWithProjectCount>> ListAsWithProjectCountAsync(WADNRDbContext dbContext)
        => await ClassificationProjections.AsWithProjectCount(dbContext.Classifications.AsNoTracking())
            .OrderBy(x => x.ClassificationSortOrder).ThenBy(x => x.DisplayName)
            .ToListAsync();

    public static async Task<ClassificationDetail?> GetByIDAsDetailAsync(WADNRDbContext dbContext, int id)
        => await ClassificationProjections.AsDetail(dbContext.Classifications.AsNoTracking().Where(x => x.ClassificationID == id))
            .SingleOrDefaultAsync();

    /// <summary>The ClassificationDescription column's length (varchar(300)), read from the scaffolded entity.</summary>
    public static readonly int ClassificationDescriptionMaxLength = typeof(Classification)
        .GetProperty(nameof(Classification.ClassificationDescription))!
        .GetCustomAttribute<StringLengthAttribute>()!.MaximumLength;

    /// <summary>
    /// Returns an error message if the description will not fit its column once sanitized, or null. Sanitizing can
    /// lengthen the HTML (a targeted link gains rel="noopener noreferrer"), so the stored value is what is measured.
    /// </summary>
    public static string? ValidateUpsert(ClassificationUpsertRequest dto)
    {
        var length = RichTextSanitizer.Sanitize(dto.ClassificationDescription)?.Length ?? 0;
        if (length > ClassificationDescriptionMaxLength)
        {
            return $"The description is too long: it is {length} characters as stored, including formatting, and the limit is {ClassificationDescriptionMaxLength}.";
        }

        return null;
    }

    public static async Task<ClassificationDetail?> CreateAsync(WADNRDbContext dbContext, ClassificationUpsertRequest dto)
    {
        var entity = new Classification
        {
            ClassificationSystemID = dto.ClassificationSystemID,
            DisplayName = dto.DisplayName,
            ClassificationDescription = RichTextSanitizer.Sanitize(dto.ClassificationDescription),
            ThemeColor = dto.ThemeColor,
            GoalStatement = dto.GoalStatement,
            KeyImageFileResourceID = dto.KeyImageFileResourceID,
            ClassificationSortOrder = dto.ClassificationSortOrder
        };
        dbContext.Classifications.Add(entity);
        await dbContext.SaveChangesAsync();
        return await GetByIDAsDetailAsync(dbContext, entity.ClassificationID);
    }

    public static async Task<ClassificationDetail?> UpdateAsync(WADNRDbContext dbContext, int id, ClassificationUpsertRequest dto)
    {
        var entity = await dbContext.Classifications.FirstAsync(x => x.ClassificationID == id);
        entity.ClassificationSystemID = dto.ClassificationSystemID;
        entity.DisplayName = dto.DisplayName;
        entity.ClassificationDescription = RichTextSanitizer.Sanitize(dto.ClassificationDescription);
        entity.ThemeColor = dto.ThemeColor;
        entity.GoalStatement = dto.GoalStatement;
        entity.KeyImageFileResourceID = dto.KeyImageFileResourceID;
        entity.ClassificationSortOrder = dto.ClassificationSortOrder;
        await dbContext.SaveChangesAsync();
        return await GetByIDAsDetailAsync(dbContext, entity.ClassificationID);
    }

    public static async Task<List<ClassificationGridRow>> UpdateSortOrderAsync(WADNRDbContext dbContext, List<SortOrderUpdateItem> updates)
    {
        var ids = updates.Select(u => u.ID).ToList();
        var entities = await dbContext.Classifications.Where(x => ids.Contains(x.ClassificationID)).ToListAsync();
        foreach (var entity in entities)
        {
            var update = updates.First(u => u.ID == entity.ClassificationID);
            entity.ClassificationSortOrder = update.SortOrder;
        }
        await dbContext.SaveChangesAsync();
        return await ListAsGridRowAsync(dbContext);
    }

    public static async Task<bool> DeleteAsync(WADNRDbContext dbContext, int id)
    {
        var deleted = await dbContext.Classifications.Where(x => x.ClassificationID == id).ExecuteDeleteAsync();
        return deleted > 0;
    }
}
