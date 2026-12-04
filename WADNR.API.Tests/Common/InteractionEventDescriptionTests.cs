using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using WADNR.EFModels.Entities;
using WADNR.Models.DataTransferObjects;

namespace WADNR.API.Tests;

/// <summary>
/// The interaction/event description is plain text typed into a textarea, and the edit modal loads the stored value
/// straight back into it, so it is stored as entered. HTML-encoding it on save would show "&amp;lt;" in the textarea
/// and on the detail page; the detail page runs it through DOMPurify instead. Uses the in-memory provider,
/// which cannot run UpdateAsync (it uses ExecuteDeleteAsync); Update assigns the description the same way.
/// </summary>
[TestClass]
public class InteractionEventDescriptionTests
{
    private const string PlainText = "Survey < 10 acres & follow up";

    private static WADNRDbContext NewInMemoryContext()
    {
        var options = new DbContextOptionsBuilder<WADNRDbContext>()
            .UseInMemoryDatabase(databaseName: Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning))
            .Options;
        return new WADNRDbContext(options);
    }

    private static InteractionEventUpsertRequest Request(string description) => new()
    {
        InteractionEventTypeID = 1,
        InteractionEventTitle = "Site visit",
        InteractionEventDescription = description,
        InteractionEventDate = new DateOnly(2026, 12, 1)
    };

    [TestMethod]
    public async Task CreateStoresPlainTextAsEntered()
    {
        await using var db = NewInMemoryContext();

        await InteractionEvents.CreateAsync(db, Request(PlainText));

        Assert.AreEqual(PlainText, (await db.InteractionEvents.AsNoTracking().SingleAsync()).InteractionEventDescription);
    }
}
