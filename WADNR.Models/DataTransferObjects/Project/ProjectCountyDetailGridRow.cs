namespace WADNR.Models.DataTransferObjects;

public class ProjectCountyDetailGridRow
{
    public int ProjectID { get; set; }
    public string ProjectName { get; set; } = string.Empty;
    public string ProjectStageName { get; set; } = string.Empty;
    public OrganizationLookupItem? LeadImplementer { get; set; }
    public ProjectTypeLookupItem? ProjectType { get; set; }
    public List<PriorityLandscapeLookupItem> PriorityLandscapes { get; set; } = new();
    public double? Latitude { get; set; }
    public double? Longitude { get; set; }
}