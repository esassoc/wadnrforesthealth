using System.Text.Json.Serialization;

namespace WADNR.Models.DataTransferObjects.GisBulkImport;

public class GisBulkImportResult
{
    public int ProjectsCreated { get; set; }
    public int ProjectsUpdated { get; set; }
    public int ProjectsSkipped { get; set; }
    public int ProjectsBlocked { get; set; }
    public int TreatmentsCreated { get; set; }
    public int LocationsCreated { get; set; }
    public List<GisBulkImportProjectResult> CreatedProjects { get; set; } = new();
    public List<GisBulkImportProjectResult> UpdatedProjects { get; set; } = new();
    public List<GisBulkImportProjectResult> BlockedProjects { get; set; } = new();
    public List<string> Warnings { get; set; } = new();

    /// <summary>Server-side only: tells a failure apart from the informational entries in Warnings.</summary>
    [JsonIgnore]
    public bool TreatmentImportFailed { get; set; }
}

public class GisBulkImportProjectResult
{
    public int ProjectID { get; set; }
    public string ProjectName { get; set; }
}
