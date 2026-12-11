using WADNR.EFModels.Entities;
using WADNR.Models.DataTransferObjects;

namespace WADNR.API.Tests;

/// <summary>
/// The classification description is a varchar(300) column, and sanitizing can lengthen it, so the sanitized length is
/// what is validated. No database needed.
/// </summary>
[TestClass]
public class ClassificationValidationTests
{
    [TestMethod]
    public void ReadsTheColumnLength()
    {
        Assert.AreEqual(300, Classifications.ClassificationDescriptionMaxLength);
    }

    [TestMethod]
    public void AcceptsADescriptionThatFitsOnceSanitized()
    {
        var dto = new ClassificationUpsertRequest { ClassificationDescription = "<p>" + new string('a', 293) + "</p>" };

        Assert.IsNull(Classifications.ValidateUpsert(dto));
    }

    [TestMethod]
    public void RefusesADescriptionThatSanitizingPushesPastTheColumn()
    {
        // 290 characters as entered; the sanitizer adds rel="noopener noreferrer" (26 characters) to the targeted link.
        var link = "<a href=\"https://example.com/\" target=\"_blank\">x</a>";
        var dto = new ClassificationUpsertRequest { ClassificationDescription = "<p>" + new string('a', 290 - link.Length - 7) + link + "</p>" };
        Assert.AreEqual(290, dto.ClassificationDescription.Length);

        var error = Classifications.ValidateUpsert(dto);

        Assert.IsNotNull(error);
        Assert.Contains("300", error);
    }
}
