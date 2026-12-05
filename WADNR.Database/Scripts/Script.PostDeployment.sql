

PRINT 'Running Script.PostDeployment.sql';

:r .\LookupTables\Script.PostDeployment.LookupTables.sql
GO
:r .\ReleaseScripts\Script.PostDeployment.ReleaseScripts.sql
GO
:r .\Utility\Script.PostDeployment.Utility.sql
GO
:r .\Security\Script.PostDeployment.GeoServerReader.sql
GO




