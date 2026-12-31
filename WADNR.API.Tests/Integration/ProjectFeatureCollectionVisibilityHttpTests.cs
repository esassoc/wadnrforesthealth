using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using NetTopologySuite.Geometries;
using WADNR.API.Controllers;
using WADNR.API.Tests.Helpers;
using WADNR.EFModels.Entities;

namespace WADNR.API.Tests.Integration;

/// <summary>
/// Checks that the project map endpoints on the geographic area pages apply ProjectVisibility.
/// </summary>
[TestClass]
[DoNotParallelize]
public class ProjectFeatureCollectionVisibilityHttpTests
{
    private int _approvedProjectID;
    private int _pendingProjectID;

    [TestInitialize]
    public async Task TestInitialize()
    {
        var dbContext = AssemblySteps.DbContext;
        dbContext.ChangeTracker.Clear();
        AssemblySteps.SetCurrentUser(AssemblySteps.TestAdminPersonID);

        var approvedProject = await ProjectHelper.CreateApprovedProjectWithValidLookupsAsync(dbContext, AssemblySteps.TestAdminPersonID);
        _approvedProjectID = approvedProject.ProjectID;
        var pendingProject = await ProjectHelper.CreatePendingApprovalProjectWithValidLookupsAsync(dbContext, AssemblySteps.TestAdminPersonID);
        _pendingProjectID = pendingProject.ProjectID;

        // A public project type, so approval status is the only thing that can hide the pending project.
        var publicProjectTypeID = await dbContext.ProjectTypes
            .Where(x => !x.LimitVisibilityToAdmin)
            .Select(x => x.ProjectTypeID)
            .FirstAsync();
        foreach (var project in new[] { approvedProject, pendingProject })
        {
            project.ProjectTypeID = publicProjectTypeID;
            project.ProjectLocationPoint = new Point(-120.5, 47.5) { SRID = 4326 };
        }
        await dbContext.SaveChangesWithNoAuditingAsync();
    }

    [TestCleanup]
    public async Task TestCleanup()
    {
        AssemblySteps.DbContext.ChangeTracker.Clear();
        foreach (var projectID in new[] { _approvedProjectID, _pendingProjectID }.Where(x => x != 0))
        {
            await ProjectHelper.DeleteProjectAsync(AssemblySteps.DbContext, projectID);
        }
    }

    [TestMethod]
    public async Task ListProjectsFeatureCollectionForCountyID_ReturnsPendingProjectToAdminOnly()
    {
        var countyID = await AssemblySteps.DbContext.Counties.Select(x => x.CountyID).FirstAsync();
        AssemblySteps.DbContext.ProjectCounties.AddRange(
            new ProjectCounty { ProjectID = _approvedProjectID, CountyID = countyID },
            new ProjectCounty { ProjectID = _pendingProjectID, CountyID = countyID });
        await AssemblySteps.DbContext.SaveChangesWithNoAuditingAsync();

        await AssertPendingProjectReturnedToAdminOnly(
            RouteHelper.GetRouteFor<CountyController>(c => c.ListProjectsFeatureCollectionForCountyID(countyID)));
    }

    [TestMethod]
    public async Task ListProjectsFeatureCollectionForDNRUplandRegionID_ReturnsPendingProjectToAdminOnly()
    {
        var dnrUplandRegionID = await AssemblySteps.DbContext.DNRUplandRegions.Select(x => x.DNRUplandRegionID).FirstAsync();
        AssemblySteps.DbContext.ProjectRegions.AddRange(
            new ProjectRegion { ProjectID = _approvedProjectID, DNRUplandRegionID = dnrUplandRegionID },
            new ProjectRegion { ProjectID = _pendingProjectID, DNRUplandRegionID = dnrUplandRegionID });
        await AssemblySteps.DbContext.SaveChangesWithNoAuditingAsync();

        await AssertPendingProjectReturnedToAdminOnly(
            RouteHelper.GetRouteFor<DNRUplandRegionController>(c => c.ListProjectsFeatureCollectionForDNRUplandRegionID(dnrUplandRegionID)));
    }

    [TestMethod]
    public async Task ListProjectsFeatureCollectionForPriorityLandscapeID_ReturnsPendingProjectToAdminOnly()
    {
        var priorityLandscapeID = await AssemblySteps.DbContext.PriorityLandscapes.Select(x => x.PriorityLandscapeID).FirstAsync();
        AssemblySteps.DbContext.ProjectPriorityLandscapes.AddRange(
            new ProjectPriorityLandscape { ProjectID = _approvedProjectID, PriorityLandscapeID = priorityLandscapeID },
            new ProjectPriorityLandscape { ProjectID = _pendingProjectID, PriorityLandscapeID = priorityLandscapeID });
        await AssemblySteps.DbContext.SaveChangesWithNoAuditingAsync();

        await AssertPendingProjectReturnedToAdminOnly(
            RouteHelper.GetRouteFor<PriorityLandscapeController>(c => c.ListProjectsFeatureCollectionForPriorityLandscapeID(priorityLandscapeID)));
    }

    private async Task AssertPendingProjectReturnedToAdminOnly(string route)
    {
        var adminProjectIDs = await GetProjectIDsAsync(AssemblySteps.AdminHttpClient, route);
        var anonymousProjectIDs = await GetProjectIDsAsync(AssemblySteps.UnauthenticatedHttpClient, route);

        CollectionAssert.Contains(adminProjectIDs, _approvedProjectID);
        CollectionAssert.Contains(adminProjectIDs, _pendingProjectID);
        CollectionAssert.Contains(anonymousProjectIDs, _approvedProjectID);
        CollectionAssert.DoesNotContain(anonymousProjectIDs, _pendingProjectID);
    }

    private static async Task<List<int>> GetProjectIDsAsync(HttpClient httpClient, string route)
    {
        var result = await httpClient.GetAsync(route);
        var content = await result.Content.ReadAsStringAsync();
        Assert.IsTrue(result.IsSuccessStatusCode, $"Route: {route}\n{content}");

        using var document = JsonDocument.Parse(content);
        return document.RootElement.GetProperty("features").EnumerateArray()
            .Select(x => x.GetProperty("properties").GetProperty("ProjectID").GetInt32())
            .ToList();
    }
}
