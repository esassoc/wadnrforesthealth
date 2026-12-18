
create procedure dbo.procImportTreatmentsFromGisUploadAttempt
(
    @piGisUploadAttemptID int,
    @projectIdentifierGisMetadataAttributeID int,
    @footprintAcresMetadataAttributeID int,
    @treatedAcresMetadataAttributeID int,
    @treatmentTypeMetadataAttributeID int,
    @treatmentDetailedActivityTypeMetadataAttributeID int,
    @treatmentTypeID int,
    @treatmentDetailedActivityTypeID int,
    @isFlattened bit,
    @pruningAcresMetadataAttributeID int,
    @thinningAcresMetadataAttributeID int,
    @chippingAcresMetadataAttributeID int,
    @masticationAcresMetadataAttributeID int,
    @grazingAcresMetadataAttributeID int,
    @lopScatterAcresMetadataAttributeID int,
    @biomassRemovalAcresMetadataAttributeID int,
    @handPileAcresMetadataAttributeID int,
    @handPileBurnAcresMetadataAttributeID int,
    @machineBurnAcresMetadataAttributeID int,
    @broadcastBurnAcresMetadataAttributeID int,
    @otherBurnAcresMetadataAttributeID int,
    @startDateMetadataAttributeID int,
    @endDateMetadataAttributeID int
)
as


declare @programID int;
set @programID = (select giuso.ProgramID from dbo.GisUploadAttempt gia join dbo.GisUploadSourceOrganization giuso on giuso.GisUploadSourceOrganizationID = gia.GisUploadSourceOrganizationID where gia.GisUploadAttemptID = @piGisUploadAttemptID);


-- WADNR-2150: For flattened imports (e.g. LOA) there is no single treatment-type/activity column to
-- crosswalk; each treatment is derived from a per-activity acre column. Capture the source acre-column
-- header (e.g. 'prune_acres') as the imported text so the GDB export shows the feed's origin label.
-- Resolves to NULL when an acre attribute is unmapped (-1), which is the desired "no source" behavior.
declare @pruningAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @pruningAcresMetadataAttributeID);
declare @thinningAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @thinningAcresMetadataAttributeID);
declare @chippingAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @chippingAcresMetadataAttributeID);
declare @masticationAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @masticationAcresMetadataAttributeID);
declare @grazingAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @grazingAcresMetadataAttributeID);
declare @lopScatterAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @lopScatterAcresMetadataAttributeID);
declare @biomassRemovalAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @biomassRemovalAcresMetadataAttributeID);
declare @handPileAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @handPileAcresMetadataAttributeID);
declare @handPileBurnAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @handPileBurnAcresMetadataAttributeID);
declare @machineBurnAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @machineBurnAcresMetadataAttributeID);
declare @broadcastBurnAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @broadcastBurnAcresMetadataAttributeID);
declare @otherAcresColName varchar(500) = (select GisMetadataAttributeName from dbo.GisMetadataAttribute where GisMetadataAttributeID = @otherBurnAcresMetadataAttributeID);


-- Narrow this attempt's staged features and their metadata into temp tables before anything joins to
-- them. dbo.GisFeature holds ~2.5M rows and dbo.GisFeatureMetadataAttribute ~30M, and the upload that
-- just ran inserted this attempt's rows moments ago, so column statistics still estimate roughly one
-- matching row. The optimizer therefore picked nested loops over both tables and the INSERT below did
-- 160 million logical reads on its first execution against a fresh attempt, taking ~45s; re-running the
-- same proc afterwards reused a plan compiled once the rows existed and did 2.5 million in ~3s.
-- Production always hits the first case, because every import uploads immediately before importing.
--
-- Temp tables get their own statistics from actual contents, so cardinality stops being a guess. Every
-- column is carried across, which keeps the existing predicates (including the redundant
-- GisUploadAttemptID filter) valid without touching them.
if object_id('tempdb.dbo.#AttemptFeature') is not null drop table #AttemptFeature
--
-- Area features only. Everything below writes a ProjectLocation and a Treatment per feature, and a point
-- feature must produce neither: it is imported as the project's simple location instead. MakeValid comes
-- first because STDimension throws (error 24144) on an invalid instance, and staged polygons can be invalid.
select * into #AttemptFeature from dbo.GisFeature where GisUploadAttemptID = @piGisUploadAttemptID and GisFeatureGeometry.MakeValid().STDimension() > 0
create unique clustered index IX_AttemptFeature on #AttemptFeature (GisFeatureID)

if object_id('tempdb.dbo.#AttemptMetadata') is not null drop table #AttemptMetadata
select gfma.* into #AttemptMetadata
from dbo.GisFeatureMetadataAttribute gfma
join #AttemptFeature af on af.GisFeatureID = gfma.GisFeatureID
-- Keyed attribute-first because every join below filters one specific GisMetadataAttributeID.
create clustered index IX_AttemptMetadata on #AttemptMetadata (GisMetadataAttributeID, GisFeatureID)


if object_id('tempdb.dbo.#tempTreatmentsForDelete') is not null drop table #tempTreatmentsForDelete
select p.ProjectID, t.TreatmentID, pl.ProjectLocationID 
into #tempTreatmentsForDelete
from dbo.Project p
join dbo.Treatment t on t.ProjectID = p.ProjectID
join dbo.ProjectLocation pl on t.ProjectLocationID = pl.ProjectLocationID
where  p.ProjectGisIdentifier in (
	select distinct gfma.GisFeatureMetadataAttributeValue 
	from #AttemptFeature gf 
    join #AttemptMetadata gfma on gfma.GisFeatureID = gf.GisFeatureID 
    where gfma.GisMetadataAttributeID = @projectIdentifierGisMetadataAttributeID and gf.GisUploadAttemptID = @piGisUploadAttemptID)
		and t.ProgramID = @programID

delete from dbo.Treatment where TreatmentID in (select TreatmentID from #tempTreatmentsForDelete)

delete from dbo.ProjectLocation where ProjectLocationID in (select ProjectLocationID from #tempTreatmentsForDelete)


if object_id('tempdb.dbo.#tempTreatments') is not null drop table #tempTreatments

CREATE TABLE #tempTreatments(TemporaryTreatmentCacheID [int] IDENTITY(1,1) NOT NULL,
	[ProjectID] [int] NOT NULL,
    ProjectLocationGeometry [geometry] NOT NULL,
	[TreatmentStartDate] [datetime] NULL,
	[TreatmentEndDate] [datetime] NULL,
	[TreatmentFootprintAcres] [decimal](38, 10) NOT NULL,
    [TreatedAcres] [decimal](38, 10) NULL,
	[TreatmentNotes] [varchar](2000) NULL,
	[TreatmentTypeID] [int] NOT NULL,
    [TreatmentDetailedActivityTypeID] [int] not null,
    TreatmentTypeImportedText varchar(200),
    [TreatmentDetailedActivityTypeImportedText] varchar(200),
    PruningAcres [decimal](38, 10) NULL,
    ThinningAcres [decimal](38, 10) NULL,
    ChippingAcres [decimal](38, 10) NULL,
    MasticationAcres [decimal](38, 10) NULL,
    GrazingAcres [decimal](38, 10) NULL,
    LopScatterAcres [decimal](38, 10) NULL,
    BiomassRemovalAcres [decimal](38, 10) NULL,
    HandPileAcres [decimal](38, 10) NULL,
    HandPileBurnAcres [decimal](38, 10) NULL,
    MachineBurnAcres [decimal](38, 10) NULL,
    BroadcastBurnAcres [decimal](38, 10) NULL,
    OtherAcres [decimal](38, 10) NULL)



INSERT INTO #tempTreatments
           ([ProjectID]
           ,ProjectLocationGeometry
           ,[TreatmentStartDate]
           ,[TreatmentEndDate]
           ,[TreatmentFootprintAcres]
           ,[TreatedAcres]
           ,[TreatmentNotes]
           ,[TreatmentTypeID]
           ,[TreatmentDetailedActivityTypeID]
           ,[TreatmentTypeImportedText]
           ,[TreatmentDetailedActivityTypeImportedText]
           ,PruningAcres
           ,ThinningAcres
           ,ChippingAcres
           ,MasticationAcres
           ,GrazingAcres
           ,LopScatterAcres
           ,BiomassRemovalAcres
           ,HandPileAcres
           ,HandPileBurnAcres
           ,MachineBurnAcres
           ,BroadcastBurnAcres
           ,OtherAcres)



select p.ProjectID
, x.GisFeatureGeometry.MakeValid()
, case when guso.ApplyStartDateToTreatments = 1 then coalesce(TRY_PARSE(x.StartDate AS DATETIME), dbo.fConvertDateTimeUtcToPacificStandardTime(dbo.fUnixTimeToDateTime2(TRY_PARSE(x.StartDate AS bigint))), null) else null end as TreatmentStartDate
, case when guso.ApplyEndDateToTreatments = 1 then coalesce(TRY_PARSE(x.EndDate AS DATETIME), dbo.fConvertDateTimeUtcToPacificStandardTime(dbo.fUnixTimeToDateTime2(TRY_PARSE(x.EndDate AS bigint))), null) else null end as TreatmentEndDate
, case  when @footprintAcresMetadataAttributeID = -1 then isnull(CalculatedArea,0)
        else isnull(TRY_PARSE(x.FootprintAcres AS decimal(38,10)),0) end  as [TreatmentFootprintAcres]
, case  when @treatedAcresMetadataAttributeID = -1 then isnull(CalculatedArea,0)
        else isnull(TRY_PARSE(x.TreatedAcres AS decimal(38,10)),0) end  as [TreatedAcres]
, null
, @treatmentTypeID -- TreatmentTypeID
, @treatmentDetailedActivityTypeID -- TreatmentDetailedActivityTypeID
, x.TreatmentTypeImportedText
, x.TreatmentDetailedActivityTypeImportedText
, isnull(TRY_PARSE(x.PruningAcres AS decimal(38,10)),0)  as PruningAcres
, isnull(TRY_PARSE(x.ThinningAcres AS decimal(38,10)),0)  as ThinningAcres
, isnull(TRY_PARSE(x.ChippingAcres AS decimal(38,10)),0)  as ChippingAcres
, isnull(TRY_PARSE(x.MasticationAcres AS decimal(38,10)),0)  as MasticationAcres
, isnull(TRY_PARSE(x.GrazingAcres AS decimal(38,10)),0)  as GrazingAcres
, isnull(TRY_PARSE(x.LopScatterAcres AS decimal(38,10)),0)  as LopScatterAcres
, isnull(TRY_PARSE(x.BiomassRemovalAcres AS decimal(38,10)),0)  as BiomassRemovalAcres
, isnull(TRY_PARSE(x.HandPileAcres AS decimal(38,10)),0)  as HandPileAcres
, isnull(TRY_PARSE(x.HandPileBurnAcres AS decimal(38,10)),0)  as HandPileBurnAcres
, isnull(TRY_PARSE(x.MachineBurnAcres AS decimal(38,10)),0)  as MachineBurnAcres
, isnull(TRY_PARSE(x.BroadcastBurnAcres AS decimal(38,10)),0)  as BroadcastBurnAcres
, isnull(TRY_PARSE(x.OtherAcres AS decimal(38,10)),0)  as OtherAcres
 from dbo.Project p
 join dbo.ProjectProgram pp on p.ProjectID = pp.ProjectID
join (
        select gf.GisFeatureGeometry
        , gf.CalculatedArea
        , gfma.GisFeatureMetadataAttributeValue
        , gfmaFootprint.GisFeatureMetadataAttributeValue as FootprintAcres
        , gfmaTreated.GisFeatureMetadataAttributeValue as TreatedAcres 
        , gfmaTreatmentType.GisFeatureMetadataAttributeValue as TreatmentTypeImportedText
        , gfmaTreatmentDetailedActivityType.GisFeatureMetadataAttributeValue as TreatmentDetailedActivityTypeImportedText
        , gfmaPruning.GisFeatureMetadataAttributeValue as PruningAcres
        , gfmaThinning.GisFeatureMetadataAttributeValue as ThinningAcres
        , gfmaChipping.GisFeatureMetadataAttributeValue as ChippingAcres
        , gfmaMastication.GisFeatureMetadataAttributeValue as MasticationAcres
        , gfmaGrazing.GisFeatureMetadataAttributeValue as GrazingAcres
        , gfmaLopScatter.GisFeatureMetadataAttributeValue as LopScatterAcres
        , gfmaBiomassRemoval.GisFeatureMetadataAttributeValue as BiomassRemovalAcres
        , gfmaHandPile.GisFeatureMetadataAttributeValue as HandPileAcres
        , gfmaHandPileBurn.GisFeatureMetadataAttributeValue as HandPileBurnAcres
        , gfmaMachineBurn.GisFeatureMetadataAttributeValue as MachineBurnAcres
        , gfmaBroadcastBurn.GisFeatureMetadataAttributeValue as BroadcastBurnAcres
        , gfmaOther.GisFeatureMetadataAttributeValue as OtherAcres
        , gfmaStartDate.GisFeatureMetadataAttributeValue as StartDate
        , gfmaEndDate.GisFeatureMetadataAttributeValue as EndDate
        from #AttemptFeature gf
        join #AttemptMetadata gfma on gfma.GisFeatureID = gf.GisFeatureID
        left join #AttemptMetadata gfmaFootprint on gfmaFootprint.GisFeatureID = gf.GisFeatureID and gfmaFootprint.GisMetadataAttributeID = @footprintAcresMetadataAttributeID
        left join #AttemptMetadata gfmaTreated on gfmaTreated.GisFeatureID = gf.GisFeatureID and gfmaTreated.GisMetadataAttributeID = @treatedAcresMetadataAttributeID
        left join #AttemptMetadata gfmaTreatmentType on gfmaTreatmentType.GisFeatureID = gf.GisFeatureID and gfmaTreatmentType.GisMetadataAttributeID = @treatmentTypeMetadataAttributeID
        left join #AttemptMetadata gfmaTreatmentDetailedActivityType on gfmaTreatmentDetailedActivityType.GisFeatureID = gf.GisFeatureID and gfmaTreatmentDetailedActivityType.GisMetadataAttributeID = @treatmentDetailedActivityTypeMetadataAttributeID
        left join #AttemptMetadata gfmaPruning on gfmaPruning.GisFeatureID = gf.GisFeatureID and gfmaPruning.GisMetadataAttributeID = @pruningAcresMetadataAttributeID
        left join #AttemptMetadata gfmaThinning on gfmaThinning.GisFeatureID = gf.GisFeatureID and gfmaThinning.GisMetadataAttributeID = @thinningAcresMetadataAttributeID
        left join #AttemptMetadata gfmaChipping on gfmaChipping.GisFeatureID = gf.GisFeatureID and gfmaChipping.GisMetadataAttributeID = @chippingAcresMetadataAttributeID
        left join #AttemptMetadata gfmaMastication on gfmaMastication.GisFeatureID = gf.GisFeatureID and gfmaMastication.GisMetadataAttributeID = @masticationAcresMetadataAttributeID
        left join #AttemptMetadata gfmaGrazing on gfmaGrazing.GisFeatureID = gf.GisFeatureID and gfmaGrazing.GisMetadataAttributeID = @grazingAcresMetadataAttributeID
        left join #AttemptMetadata gfmaLopScatter on gfmaLopScatter.GisFeatureID = gf.GisFeatureID and gfmaLopScatter.GisMetadataAttributeID = @lopScatterAcresMetadataAttributeID
        left join #AttemptMetadata gfmaBiomassRemoval on gfmaBiomassRemoval.GisFeatureID = gf.GisFeatureID and gfmaBiomassRemoval.GisMetadataAttributeID = @biomassRemovalAcresMetadataAttributeID
        left join #AttemptMetadata gfmaHandPile on gfmaHandPile.GisFeatureID = gf.GisFeatureID and gfmaHandPile.GisMetadataAttributeID = @handPileAcresMetadataAttributeID
        left join #AttemptMetadata gfmaHandPileBurn on gfmaHandPileBurn.GisFeatureID = gf.GisFeatureID and gfmaHandPileBurn.GisMetadataAttributeID = @handPileBurnAcresMetadataAttributeID
        left join #AttemptMetadata gfmaMachineBurn on gfmaMachineBurn.GisFeatureID = gf.GisFeatureID and gfmaMachineBurn.GisMetadataAttributeID = @machineBurnAcresMetadataAttributeID
        left join #AttemptMetadata gfmaBroadcastBurn on gfmaBroadcastBurn.GisFeatureID = gf.GisFeatureID and gfmaBroadcastBurn.GisMetadataAttributeID = @broadcastBurnAcresMetadataAttributeID
        left join #AttemptMetadata gfmaOther on gfmaOther.GisFeatureID = gf.GisFeatureID and gfmaOther.GisMetadataAttributeID = @otherBurnAcresMetadataAttributeID
        left join #AttemptMetadata gfmaStartDate on gfmaStartDate.GisFeatureID = gf.GisFeatureID and gfmaStartDate.GisMetadataAttributeID = @startDateMetadataAttributeID
        left join #AttemptMetadata gfmaEndDate on gfmaEndDate.GisFeatureID = gf.GisFeatureID and gfmaEndDate.GisMetadataAttributeID = @endDateMetadataAttributeID
        where gfma.GisMetadataAttributeID = @projectIdentifierGisMetadataAttributeID 
        and gf.GisUploadAttemptID = @piGisUploadAttemptID)
   x on x.GisFeatureMetadataAttributeValue = p.ProjectGisIdentifier
   join dbo.GisUploadAttempt as gua on gua.GisUploadAttemptID = p.CreateGisUploadAttemptID
   join dbo.GisUploadSourceOrganization as guso on guso.GisUploadSourceOrganizationID = gua.GisUploadSourceOrganizationID
where  p.ProjectGisIdentifier in (select distinct gfma.GisFeatureMetadataAttributeValue from #AttemptFeature gf 
                        join #AttemptMetadata gfma on gfma.GisFeatureID = gf.GisFeatureID 
                        where gfma.GisMetadataAttributeID = @projectIdentifierGisMetadataAttributeID and gf.GisUploadAttemptID = @piGisUploadAttemptID)
               and pp.ProgramID = @programID


-- A feature with no positive treated acres would yield only zero-acre treatments, and the location
-- created for it would be an empty polygon on the project map. Drop it before either is written.
-- Flattened features with some positive activity columns stay; the per-activity inserts below skip
-- the zero columns individually.
delete from #tempTreatments
where (@isFlattened = 0 and isnull(TreatedAcres, 0) <= 0)
   or (@isFlattened = 1
       and PruningAcres <= 0 and ThinningAcres <= 0 and ChippingAcres <= 0 and MasticationAcres <= 0
       and GrazingAcres <= 0 and LopScatterAcres <= 0 and BiomassRemovalAcres <= 0 and HandPileAcres <= 0
       and HandPileBurnAcres <= 0 and MachineBurnAcres <= 0 and BroadcastBurnAcres <= 0 and OtherAcres <= 0)


--ProjectLocationTypeID 2 is TreatmentArea
insert into dbo.ProjectLocation(ProjectLocationGeometry, TemporaryTreatmentCacheID, ProjectID, ProjectLocationTypeID, ProjectLocationName)
select 
	x.ProjectLocationGeometry
	, x.TemporaryTreatmentCacheID
	, x.ProjectID
	, 2 as ProjectLocationTypeID
	, CONCAT('Imported Treatment Area ', x.ProjectID, ' ', x.TemporaryTreatmentCacheID, @piGisUploadAttemptID) as ProjectLocationName 
from #tempTreatments x


if(@isFlattened = 0)
begin


    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID
               , x.TreatmentTypeID
               , x.TreatmentDetailedActivityTypeID
               , x.TreatmentTypeImportedText
               , x.TreatmentDetailedActivityTypeImportedText
               , @piGisUploadAttemptID
               , x.TreatedAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.TreatedAcres > 0
end

if(@isFlattened = 1)
begin

    ----Pruning--------------------------------------------------------------------------------
     insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
               , @programID
               , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 2 -- Pruning
               , @pruningAcresColName
               , @pruningAcresColName
               , @piGisUploadAttemptID
               , x.PruningAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.PruningAcres > 0


    ----Thinning--------------------------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                , @programID
                , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 3 -- Thinning
               , @thinningAcresColName
               , @thinningAcresColName
               , @piGisUploadAttemptID
               , x.ThinningAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.ThinningAcres > 0



    --Chipping-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
      , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 1 -- chipping
               , @chippingAcresColName
               , @chippingAcresColName
               , @piGisUploadAttemptID
               , x.ChippingAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.ChippingAcres > 0


    --Mastication-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 4 -- Mastication
               , @masticationAcresColName
               , @masticationAcresColName
               , @piGisUploadAttemptID
               , x.MasticationAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.MasticationAcres > 0

    --Grazing-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
               , @programID
               , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 5 -- Grazing
               , @grazingAcresColName
               , @grazingAcresColName
               , @piGisUploadAttemptID
               , x.GrazingAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.GrazingAcres > 0


    --Lop and Scatter-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 6 -- Lop and Scatter
               , @lopScatterAcresColName
               , @lopScatterAcresColName
               , @piGisUploadAttemptID
               , x.LopScatterAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.LopScatterAcres > 0

    --Biomass Removal-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 7 -- Biomass Removal
               , @biomassRemovalAcresColName
               , @biomassRemovalAcresColName
               , @piGisUploadAttemptID
               , x.BiomassRemovalAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.BiomassRemovalAcres > 0

    --Hand Pile-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 3 -- non-commercial
               , 8 -- Hand Pile
               , @handPileAcresColName
               , @handPileAcresColName
               , @piGisUploadAttemptID
               , x.HandPileAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.HandPileAcres > 0


    --Hand Pile Burn-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 ,@programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 2 -- burn
               , 10 -- Hand Pile Burn
               , @handPileBurnAcresColName
               , @handPileBurnAcresColName
               , @piGisUploadAttemptID
               , x.HandPileBurnAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.HandPileBurnAcres > 0


    --Machine Burn-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID 
               , 2 -- burn
               , 11 -- Machine Burn
               , @machineBurnAcresColName
               , @machineBurnAcresColName
               , @piGisUploadAttemptID
               , x.MachineBurnAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.MachineBurnAcres > 0


    --Broadcast Burn-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID
               , 2 -- fire
               , 9 -- Broadcast Burn
               , @broadcastBurnAcresColName
               , @broadcastBurnAcresColName
               , @piGisUploadAttemptID
               , x.BroadcastBurnAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.BroadcastBurnAcres > 0


    --Other-------------------------------------------------------------
    insert into dbo.Treatment ([ProjectID]
               , [ProgramID]
               , ImportedFromGis
               ,[TreatmentStartDate]
               ,[TreatmentEndDate]
               ,[TreatmentFootprintAcres]
               ,[TreatmentNotes]
               , ProjectLocationID
               , TreatmentTypeID
               , TreatmentDetailedActivityTypeID
               , TreatmentTypeImportedText
               , TreatmentDetailedActivityTypeImportedText
               , CreateGisUploadAttemptID
               , TreatmentTreatedAcres)

    select 

                 x.ProjectID
                 , @programID
                 , 1
               , x.TreatmentStartDate
               , x.TreatmentEndDate
               , x.TreatmentFootprintAcres
               , x.TreatmentNotes
               , pl.ProjectLocationID
               , 3 -- non-commercial
               , 13 -- Other
               , @otherAcresColName
               , @otherAcresColName
               , @piGisUploadAttemptID
               , x.OtherAcres

    from #tempTreatments x
    join dbo.ProjectLocation pl on pl.TemporaryTreatmentCacheID = x.TemporaryTreatmentCacheID
    where x.OtherAcres > 0
end


update dbo.ProjectLocation
set TemporaryTreatmentCacheID = null
-- Only the rows this run stamped carry a value; without this the statement rewrote every
-- row in dbo.ProjectLocation on every import (639,874 logical reads / 529ms measured at 173,908
-- rows, growing with the table) to clear roughly 3,000 values.
where TemporaryTreatmentCacheID is not null


if(@isFlattened = 0)
begin
    update dbo.Treatment
    set TreatmentTypeID = tt.TreatmentTypeID
    from dbo.Treatment t
    join dbo.GisUploadAttempt gua on t.CreateGisUploadAttemptID = gua.GisUploadAttemptID
    join dbo.GisUploadSourceOrganization guso on guso.GisUploadSourceOrganizationID = gua.GisUploadSourceOrganizationID
    join dbo.GisCrossWalkDefault gcwd on gcwd.GisUploadSourceOrganizationID = guso.GisUploadSourceOrganizationID and gcwd.GisCrossWalkSourceValue = t.TreatmentTypeImportedText
    join dbo.TreatmentType tt on tt.TreatmentTypeDisplayName = gcwd.GisCrossWalkMappedValue
    where gcwd.FieldDefinitionID = 468



    update dbo.Treatment
    set TreatmentDetailedActivityTypeID = tt.TreatmentDetailedActivityTypeID
    from dbo.Treatment t
    join dbo.GisUploadAttempt gua on t.CreateGisUploadAttemptID = gua.GisUploadAttemptID
    join dbo.GisUploadSourceOrganization guso on guso.GisUploadSourceOrganizationID = gua.GisUploadSourceOrganizationID
    join dbo.GisCrossWalkDefault gcwd on gcwd.GisUploadSourceOrganizationID = guso.GisUploadSourceOrganizationID and gcwd.GisCrossWalkSourceValue = t.TreatmentDetailedActivityTypeImportedText
    join dbo.TreatmentDetailedActivityType tt on tt.TreatmentDetailedActivityTypeDisplayName = gcwd.GisCrossWalkMappedValue
    where gcwd.FieldDefinitionID = 469
end


update dbo.Project
set ProjectLocationPoint = SimplePoint, ProjectLocationSimpleTypeID = 1
from dbo.Project x join (

select p.ProjectID,  geometry::UnionAggregate(pl.ProjectLocationGeometry).STCentroid() as SimplePoint  from dbo.Project p
join dbo.Treatment t on p.ProjectID = t.ProjectID
join dbo.ProjectLocation pl on pl.ProjectLocationID = t.ProjectLocationID
group by p.ProjectID) y on x.ProjectID = y.ProjectID
where x.CreateGisUploadAttemptID = @piGisUploadAttemptID
-- Only projects this run created treatments for. An attempt can be re-uploaded, and one re-uploaded as
-- points has already had its simple location set from the file, which its older treatments must not replace.
and x.ProjectID in (select tt.ProjectID from #tempTreatments tt)


/*

exec dbo.procImportTreatmentsFromGisUploadAttempt @piGisUploadAttemptID = 1, @projectIdentifierGisMetadataAttributeID = 39, 13



exec dbo.procImportTreatmentsFromGisUploadAttempt @piGisUploadAttemptID = 5141, @projectIdentifierGisMetadataAttributeID = 241, @footprintAcresMetadataAttributeID = -1, @treatedAcresMetadataAttributeID = 319, @treatmentTypeMetadataAttributeID = 317, @treatmentDetailedActivityTypeMetadataAttributeID = 317, @treatmentTypeID = 4, @treatmentDetailedActivityTypeID = 13, @isFlattened = 0, @pruningAcresMetadataAttributeID = -1, @thinningAcresMetadataAttributeID = -1, @chippingAcresMetadataAttributeID = -1, @masticationAcresMetadataAttributeID = -1, @grazingAcresMetadataAttributeID = -1, @lopScatterAcresMetadataAttributeID = -1, @biomassRemovalAcresMetadataAttributeID = -1, @handPileAcresMetadataAttributeID = -1, @handPileBurnAcresMetadataAttributeID = -1, @machineBurnAcresMetadataAttributeID = -1, @broadcastBurnAcresMetadataAttributeID = -1, @otherBurnAcresMetadataAttributeID = -1, @startDateMetadataAttributeID = -1, @endDateMetadataAttributeID = 250


select *     from dbo.Treatment t
    join dbo.GisUploadAttempt gua on t.CreateGisUploadAttemptID = gua.GisUploadAttemptID
    join dbo.GisUploadSourceOrganization guso on guso.GisUploadSourceOrganizationID = gua.GisUploadSourceOrganizationID
    join dbo.GisCrossWalkDefault gcwd on gcwd.GisUploadSourceOrganizationID = guso.GisUploadSourceOrganizationID and gcwd.GisCrossWalkSourceValue = t.TreatmentTypeImportedText
    --join dbo.TreatmentType tt on tt.TreatmentTypeDisplayName = gcwd.GisCrossWalkMappedValue
    where gcwd.FieldDefinitionID = 468  and t.ProjectID in (57366, 58042)



select *	    from dbo.Treatment t
    join dbo.GisUploadAttempt gua on t.CreateGisUploadAttemptID = gua.GisUploadAttemptID
    join dbo.GisUploadSourceOrganization guso on guso.GisUploadSourceOrganizationID = gua.GisUploadSourceOrganizationID
    join dbo.GisCrossWalkDefault gcwd on gcwd.GisUploadSourceOrganizationID = guso.GisUploadSourceOrganizationID and gcwd.GisCrossWalkSourceValue = t.TreatmentDetailedActivityTypeImportedText
    --join dbo.TreatmentDetailedActivityType tt on tt.TreatmentDetailedActivityTypeDisplayName = gcwd.GisCrossWalkMappedValue
    where gcwd.FieldDefinitionID = 469 and t.ProjectID in (57366, 58042)




	select * from dbo.TreatmentType
	select * from dbo.TreatmentDetailedActivityType


	select * from dbo.GisCrossWalkDefault as gcwd join dbo.TreatmentType tt on tt.TreatmentTypeName = gcwd.GisCrossWalkMappedValue
	where gcwd.GisCrossWalkDefaultID = 342

	select * from dbo.GisCrossWalkDefault as gcwd join dbo.TreatmentDetailedActivityType tt on tt.TreatmentDetailedActivityTypeName = gcwd.GisCrossWalkMappedValue
	where gcwd.GisCrossWalkDefaultID = 316


	select * 
	from dbo.GisUploadSourceOrganization as guso
		join dbo.GisCrossWalkDefault gcwd on gcwd.GisUploadSourceOrganizationID = guso.GisUploadSourceOrganizationID
	where 
		guso.ImportIsFlattened = 0

		select * from dbo.GisCrossWalkDefault where GisCrossWalkMappedValue in ('BroadcastBurn','NonCommercial','PrescribedFire')

	

*/