/*
Post-Deployment Script
--------------------------------------------------------------------------------------
This file is generated on every build, DO NOT modify.
--------------------------------------------------------------------------------------
*/

PRINT N'WADNR.Database - Script.PostDeployment.ReleaseScripts.sql';
GO

:r ".\0001 - Update FieldDefinitionDatum to use the default values from fielddefinition.sql"
GO
:r ".\0002 - Add FirmaPage for Classifications.sql"
GO
:r ".\0003 - Populate IsUser column on Person table.sql"
GO
:r ".\0004 - Update RTE links to new Angular routes.sql"
GO
:r ".\0005 - Strip returnUrl query params from CustomPage content.sql"
GO
:r ".\0006 - Add ApiKeyGeneratedDate to Person.sql"
GO
:r ".\0007 - WADNR-2263 Backfill FHT Project Numbers with year prefix.sql"
GO
:r ".\0008 - WADNR-2264 Delete blocked projects imported in error.sql"
GO
:r ".\0009 - WADNR-2287 Correct project types on GIS bulk imported projects.sql"
GO
:r ".\0010 - WADNR-2280 Backfill simple locations on GIS imported projects.sql"
GO
:r ".\0011 - WADNR-2277 Delete zero acre GIS imported treatments.sql"
GO

