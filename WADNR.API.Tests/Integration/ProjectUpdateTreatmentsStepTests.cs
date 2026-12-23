using WADNR.API.Tests.Helpers;
using WADNR.EFModels.Entities;

namespace WADNR.API.Tests.Integration;

/// <summary>
/// Integration tests for the Treatments step of the project update workflow.
/// </summary>
[TestClass]
[DoNotParallelize] // Tests must run sequentially - they share database state
public class ProjectUpdateTreatmentsStepTests
{
    private int _testProjectID;

    [TestInitialize]
    public async Task TestInitialize()
    {
        AssemblySteps.DbContext.ChangeTracker.Clear();
        AssemblySteps.SetCurrentUser(AssemblySteps.TestAdminPersonID);

        var project = await ProjectHelper.CreateApprovedProjectWithValidLookupsAsync(
            AssemblySteps.DbContext, AssemblySteps.TestAdminPersonID);
        _testProjectID = project.ProjectID;
    }

    [TestCleanup]
    public async Task TestCleanup()
    {
        await ProjectHelper.DeleteProjectAsync(AssemblySteps.DbContext, _testProjectID);
    }

    [TestMethod]
    public async Task GetTreatmentsStep_ReturnsDatesProgramAndZeros_WhenTreatmentHasThem()
    {
        // Arrange
        var batch = await ProjectUpdateHelper.StartBatchAsync(
            AssemblySteps.DbContext, _testProjectID, AssemblySteps.TestAdminPersonID);
        Assert.IsNotNull(batch, "Failed to start update batch");

        var program = await ProgramHelper.GetFirstProgramAsync(AssemblySteps.DbContext);
        Assert.IsNotNull(program, "No program in the database");

        // Dates away from January 1 and December 31, so a year-only value can't pass.
        var startDate = new DateOnly(2025, 3, 14);
        var endDate = new DateOnly(2025, 9, 27);
        AssemblySteps.DbContext.TreatmentUpdates.Add(new TreatmentUpdate
        {
            ProjectUpdateBatchID = batch.ProjectUpdateBatchID,
            TreatmentTypeID = TreatmentType.All.First().TreatmentTypeID,
            TreatmentDetailedActivityTypeID = TreatmentDetailedActivityType.All.First().TreatmentDetailedActivityTypeID,
            TreatmentStartDate = startDate,
            TreatmentEndDate = endDate,
            TreatmentFootprintAcres = 5,
            TreatmentTreatedAcres = 0,
            CostPerAcre = 0,
            ProgramID = program.ProgramID,
        });
        await AssemblySteps.DbContext.SaveChangesWithNoAuditingAsync();
        AssemblySteps.DbContext.ChangeTracker.Clear();

        // Act
        var step = await ProjectUpdateWorkflowSteps.GetTreatmentsStepAsync(AssemblySteps.DbContext, batch.ProjectUpdateBatchID);

        // Assert
        Assert.IsNotNull(step);
        Assert.HasCount(1, step.Treatments);
        var treatment = step.Treatments[0];
        Assert.AreEqual(startDate, treatment.TreatmentStartDate);
        Assert.AreEqual(endDate, treatment.TreatmentEndDate);
        Assert.AreEqual(program.ProgramName, treatment.ProgramName);
        Assert.AreEqual(0m, treatment.TreatmentTreatedAcres);
        Assert.AreEqual(0m, treatment.CostPerAcre);
    }
}
