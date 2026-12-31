using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using NetTopologySuite.Features;
using WADNR.API.Services;
using WADNR.API.Services.Attributes;
using WADNR.API.Services.Authorization;
using WADNR.EFModels.Entities;
using WADNR.Models.DataTransferObjects;

namespace WADNR.API.Controllers;

[ApiController]
[Route("counties")]
public class CountyController(
    WADNRDbContext dbContext,
    ILogger<CountyController> logger,
    IOptions<WADNRConfiguration> configuration)
    : SitkaController<CountyController>(dbContext, logger, configuration)
{
    [HttpGet]
    [AllowAnonymous]
    public async Task<ActionResult<IEnumerable<CountyGridRow>>> List()
    {
        var items = await Counties.ListAsGridRowAsync(DbContext);
        return Ok(items);
    }

    [HttpGet("{countyID}")]
    [AllowAnonymous]
    [EntityNotFound(typeof(County), "countyID")]
    public async Task<ActionResult<CountyDetail>> Get([FromRoute] int countyID)
    {
        var entity = await Counties.GetByIDAsDetailAsync(DbContext, countyID);
        return RequireNotNullThrowNotFound(entity, "County", countyID);
    }

    [HttpGet("{countyID}/projects")]
    [ProjectViewFeature]
    public async Task<ActionResult<IEnumerable<ProjectCountyDetailGridRow>>> ListProjectsForCountyID([FromRoute] int countyID)
    {
        var projects = await Projects.ListAsCountyDetailGridRowForUserAsync(DbContext, countyID, CallingUser);
        return Ok(projects);
    }

    [HttpPut("{countyID}/content")]
    [PageContentManageFeature]
    [EntityNotFound(typeof(County), "countyID")]
    public async Task<ActionResult<CountyDetail>> UpdateContent([FromRoute] int countyID, [FromBody] CountyContentUpsertRequest request)
    {
        var updated = await Counties.UpdateContentAsync(DbContext, countyID, request.CountyContent);
        return RequireNotNullThrowNotFound(updated, "County", countyID);
    }

    [HttpGet("{countyID}/projects/feature-collection")]
    [ProjectViewFeature]
    [EntityNotFound(typeof(County), "countyID")]
    public async Task<ActionResult<FeatureCollection>> ListProjectsFeatureCollectionForCountyID([FromRoute] int countyID)
    {
        var visibleProjects = ProjectVisibility.ApplyVisibilityFilter(DbContext.Projects, CallingUser);
        var projectsThatShouldShowOnMap = visibleProjects
            .Where(x => x.ProjectCounties.Any(y => y.CountyID == countyID));
        var featureCollection = await Projects.MapProjectFeatureCollection(projectsThatShouldShowOnMap);
        return Ok(featureCollection);
    }
}
