DECLARE @MigrationName VARCHAR(200);
SET @MigrationName = '0011 - WADNR-2277 Delete zero acre GIS imported treatments'

IF NOT EXISTS(SELECT * FROM dbo.DatabaseMigration DM WHERE DM.ReleaseScriptFileName = @MigrationName)
BEGIN
    PRINT @MigrationName;

    -- GIS imports wrote Treatment rows with zero treated acres. Almost all come from the flattened
    -- Service Forestry (LOA) feed, which wrote one treatment per activity-acre column for every polygon
    -- whether that column held acres or not; a few come from non-flattened feeds whose treated-acre value
    -- was 0. dbo.procImportTreatmentsFromGisUploadAttempt no longer writes these. This removes the ones
    -- already imported.
    --
    -- Scope: treatments with CreateGisUploadAttemptID set (GIS-imported) and treated acres 0, negative
    -- or NULL. Negative values come from source attributes (mostly the USFS NEPA feed's footprint acres,
    -- sign-flipped) and are removed along with the zeros, matching the import proc's "> 0" rule.
    -- Hand-entered treatments (CreateGisUploadAttemptID NULL) are never touched. Treatment-area
    -- locations those treatments pointed at are removed when no treatment references them afterwards, so
    -- no empty polygon is left on a project map. The same rule is applied to the copies held in
    -- project update batches (TreatmentUpdate / ProjectLocationUpdate) so open batches match the project.
    --
    -- Projects left with no treatments at all are not changed; their IDs are printed for review.
    -- Idempotent: the zero-acre predicates plus the migration guard make a re-run a no-op.

    DECLARE @TreatmentAreaProjectLocationTypeID INT =
        (SELECT ProjectLocationTypeID FROM dbo.ProjectLocationType
         WHERE LTRIM(RTRIM(ProjectLocationTypeName)) = 'TreatmentArea');

    IF @TreatmentAreaProjectLocationTypeID IS NULL
    BEGIN
        PRINT 'Skipping: could not resolve the "TreatmentArea" project location type by name.';
    END
    ELSE
    BEGIN
        -- Live project data -------------------------------------------------------------------------

        DECLARE @ZeroTreatments TABLE (TreatmentID INT PRIMARY KEY, ProjectID INT NOT NULL, ProjectLocationID INT NULL);
        INSERT INTO @ZeroTreatments (TreatmentID, ProjectID, ProjectLocationID)
        SELECT T.TreatmentID, T.ProjectID, T.ProjectLocationID
        FROM dbo.Treatment T
        WHERE T.CreateGisUploadAttemptID IS NOT NULL
          AND ISNULL(T.TreatmentTreatedAcres, 0) <= 0;

        -- Projects whose every treatment is in the delete set end up with none.
        DECLARE @EmptiedProjects TABLE (RowNumber INT NOT NULL, ProjectID INT PRIMARY KEY);
        INSERT INTO @EmptiedProjects (RowNumber, ProjectID)
        SELECT ROW_NUMBER() OVER (ORDER BY Z.ProjectID), Z.ProjectID
        FROM (SELECT DISTINCT ProjectID FROM @ZeroTreatments) Z
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.Treatment T
            WHERE T.ProjectID = Z.ProjectID
              AND T.TreatmentID NOT IN (SELECT TreatmentID FROM @ZeroTreatments));

        DECLARE @ZeroTreatmentCount INT = (SELECT COUNT(*) FROM @ZeroTreatments);
        DECLARE @EmptiedProjectCount INT = (SELECT COUNT(*) FROM @EmptiedProjects);
        PRINT 'Deleting ' + CAST(@ZeroTreatmentCount AS VARCHAR(10)) + ' zero-acre GIS-imported treatment(s).';
        PRINT CAST(@EmptiedProjectCount AS VARCHAR(10)) + ' project(s) will have no treatments left (projects are not changed):';

        -- PRINT truncates long strings, so the IDs go out in chunks of 500.
        DECLARE @Chunk INT = 0;
        DECLARE @ChunkCount INT = (@EmptiedProjectCount + 499) / 500;
        DECLARE @ProjectIDList VARCHAR(MAX);
        WHILE @Chunk < @ChunkCount
        BEGIN
            SET @ProjectIDList =
                (SELECT STRING_AGG(CAST(ProjectID AS VARCHAR(MAX)), ',') WITHIN GROUP (ORDER BY ProjectID)
                 FROM @EmptiedProjects
                 WHERE (RowNumber - 1) / 500 = @Chunk);
            PRINT @ProjectIDList;
            SET @Chunk = @Chunk + 1;
        END

        DELETE FROM dbo.Treatment
        WHERE TreatmentID IN (SELECT TreatmentID FROM @ZeroTreatments);

        DELETE PL
        FROM dbo.ProjectLocation PL
        WHERE PL.ProjectLocationID IN (SELECT ProjectLocationID FROM @ZeroTreatments WHERE ProjectLocationID IS NOT NULL)
          AND PL.ProjectLocationTypeID = @TreatmentAreaProjectLocationTypeID
          AND NOT EXISTS (SELECT 1 FROM dbo.Treatment T WHERE T.ProjectLocationID = PL.ProjectLocationID);

        PRINT 'Deleted ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' treatment-area location(s) left with no treatments.';

        -- Project update batch copies -------------------------------------------------------------

        DECLARE @ZeroTreatmentUpdates TABLE (TreatmentUpdateID INT PRIMARY KEY, ProjectLocationUpdateID INT NULL);
        INSERT INTO @ZeroTreatmentUpdates (TreatmentUpdateID, ProjectLocationUpdateID)
        SELECT TU.TreatmentUpdateID, TU.ProjectLocationUpdateID
        FROM dbo.TreatmentUpdate TU
        WHERE TU.CreateGisUploadAttemptID IS NOT NULL
          AND ISNULL(TU.TreatmentTreatedAcres, 0) <= 0;

        DELETE FROM dbo.TreatmentUpdate
        WHERE TreatmentUpdateID IN (SELECT TreatmentUpdateID FROM @ZeroTreatmentUpdates);

        PRINT 'Deleted ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' zero-acre GIS-imported treatment update row(s).';

        DELETE PLU
        FROM dbo.ProjectLocationUpdate PLU
        WHERE PLU.ProjectLocationUpdateID IN (SELECT ProjectLocationUpdateID FROM @ZeroTreatmentUpdates WHERE ProjectLocationUpdateID IS NOT NULL)
          AND PLU.ProjectLocationTypeID = @TreatmentAreaProjectLocationTypeID
          AND NOT EXISTS (SELECT 1 FROM dbo.TreatmentUpdate TU WHERE TU.ProjectLocationUpdateID = PLU.ProjectLocationUpdateID);

        PRINT 'Deleted ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' treatment-area location update row(s) left with no treatments.';
    END

    INSERT INTO dbo.DatabaseMigration(MigrationAuthorName, ReleaseScriptFileName, MigrationReason)
    SELECT 'tkamin', @MigrationName, 'WADNR-2277 - delete zero-acre GIS-imported treatments and the treatment-area locations they leave empty'
END
