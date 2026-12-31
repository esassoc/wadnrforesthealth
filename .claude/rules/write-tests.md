# Testing Patterns

> **Scope**: fullstack
> **Applies when**: Creating unit tests (*.Tests projects, *.spec.ts files)

## Cross-References

| Testing... | Also load |
|------------|-----------|
| API controllers | `/dotnet-patterns` (for controller conventions) |
| Angular components | `/angular-patterns` (for component conventions) |

---

## MSTest API Tests

Create tests in `WADNR.API.Tests` project. Running any of them needs `environment.json` (copy `environment.json.template`) and a reachable database, because `AssemblySteps` connects before the first test.

Pick the database by what the test covers:
- **Controller endpoints**: HTTP tests against the real database, in `Integration/{Entity}ControllerHttpTests.cs`. Follow an existing one, and restore any data the test changes.
- **Helper logic that needs no SQL or spatial behavior**: the in-memory provider. It cannot run raw SQL or stored procedures, and it evaluates geometry differently from SQL Server.

The template below is for controller endpoints. For the in-memory setup, see `ProjectPeopleSaveAllTests.cs`.

### Controller Test Template

```csharp
[TestClass]
[DoNotParallelize]
public class EntityControllerHttpTests
{
    private int _testEntityID;

    [TestInitialize]
    public async Task TestInitialize()
    {
        AssemblySteps.DbContext.ChangeTracker.Clear();
        AssemblySteps.SetCurrentUser(AssemblySteps.TestAdminPersonID);

        // Create the test record with a helper in WADNR.API.Tests/Helpers/
        var entity = await EntityHelper.CreateEntityAsync(AssemblySteps.DbContext);
        _testEntityID = entity.EntityID;
    }

    [TestCleanup]
    public async Task TestCleanup()
    {
        await EntityHelper.DeleteEntityAsync(AssemblySteps.DbContext, _testEntityID);
    }

    [TestMethod]
    public async Task List_ReturnsAllEntities()
    {
        var route = RouteHelper.GetRouteFor<EntityController>(c => c.List());
        var result = await AssemblySteps.AdminHttpClient.GetAsync(route);

        Assert.IsTrue(result.IsSuccessStatusCode, $"Route: {route}\n{await result.Content.ReadAsStringAsync()}");
        var entities = await result.DeserializeContentAsync<List<EntityGridRow>>();
        Assert.IsTrue(entities.Any(x => x.EntityID == _testEntityID));
    }

    [TestMethod]
    public async Task GetByID_ReturnsEntity_WhenExists()
    {
        var route = RouteHelper.GetRouteFor<EntityController>(c => c.GetByID(_testEntityID));
        var result = await AssemblySteps.AdminHttpClient.GetAsync(route);

        Assert.IsTrue(result.IsSuccessStatusCode, $"Route: {route}\n{await result.Content.ReadAsStringAsync()}");
        var entity = await result.DeserializeContentAsync<EntityDetail>();
        Assert.AreEqual(_testEntityID, entity.EntityID);
    }

    [TestMethod]
    public async Task GetByID_ReturnsNotFound_WhenNotExists()
    {
        var route = RouteHelper.GetRouteFor<EntityController>(c => c.GetByID(-1));
        var result = await AssemblySteps.AdminHttpClient.GetAsync(route);

        Assert.AreEqual(HttpStatusCode.NotFound, result.StatusCode);
    }
}
```

### Test Naming Convention

`{MethodName}_{ExpectedBehavior}_{Condition}`

Examples:
- `List_ReturnsAllEntities`
- `GetByID_ReturnsEntity_WhenExists`
- `GetByID_ReturnsNotFound_WhenNotExists`
- `Create_ReturnsCreatedEntity_WhenValid`
- `Update_ReturnsNoContent_WhenSuccessful`

---

## Vitest Angular Tests

`npm test` runs Vitest through Angular's `unit-test` builder. It only picks up specs matching `test.options.include` in `WADNR.Web/angular.json`, currently `src/app/shared/pipes/` and `src/app/shared/helpers/`. For a spec anywhere else, extend that list, or the spec never runs. Page behavior is covered by the Playwright specs in `WADNR.Web/e2e-tests/`.

AG Grid renders only the columns in view. A Playwright spec that checks a grid's full set of headers needs a wide viewport, e.g. `page.setViewportSize({ width: 2400, height: 1200 })`.

### Spec Template

Import the test functions from `vitest`. See `src/app/shared/pipes/trust-html.pipe.spec.ts` for a full example.

```typescript
import { TestBed } from "@angular/core/testing";
import { DomSanitizer } from "@angular/platform-browser";
import { beforeEach, describe, expect, it } from "vitest";
import { TrustHtmlPipe } from "./trust-html.pipe";

describe("TrustHtmlPipe", () => {
    let pipe: TrustHtmlPipe;

    beforeEach(() => {
        pipe = new TrustHtmlPipe(TestBed.inject(DomSanitizer));
    });

    it("returns a value for null input", () => {
        expect(pipe.transform(null)).toBeTruthy();
    });
});
```

### Service Mocking Pattern

Use `vi.fn()`; there is no `jasmine` global.

```typescript
import { of, throwError } from "rxjs";
import { vi } from "vitest";

const entityService = {
    getEntity: vi.fn().mockReturnValue(of(mockEntity)),
    deleteEntity: vi.fn().mockReturnValue(throwError(() => new Error("Test error"))),
};

// Provide in TestBed
providers: [{ provide: EntityService, useValue: entityService }]

// Assert
expect(entityService.getEntity).toHaveBeenCalledWith(1);
```

---

## Running Tests

### API Tests
```powershell
dotnet test WADNR.API.Tests
```

### Angular Tests
```powershell
cd WADNR.Web
npm run test:ci    # Run tests once
npm test           # Run tests in watch mode
```
