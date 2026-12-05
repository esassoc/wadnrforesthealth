/*
Keeps the GeoServer SQL account (WADNRGeo) in the GeoServerReader role and no other role, so it can
read only the vGeoServer views. Runs on every deploy because the pipeline's db-user step only adds
role memberships and never removes them, and the dacpac deploy does not manage role membership.
WADNRGeo is created by the pipeline after the database deploy, so on a brand-new database this
does nothing until the next deploy; the db-user step grants GeoServerReader in the meantime.
*/

PRINT 'Running Script.PostDeployment.GeoServerReader.sql'

IF DATABASE_PRINCIPAL_ID(N'WADNRGeo') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM sys.database_role_members rm
        WHERE rm.member_principal_id = DATABASE_PRINCIPAL_ID(N'WADNRGeo')
          AND rm.role_principal_id = DATABASE_PRINCIPAL_ID(N'GeoServerReader'))
    BEGIN
        ALTER ROLE [GeoServerReader] ADD MEMBER [WADNRGeo];
        PRINT 'Added WADNRGeo to GeoServerReader'
    END

    DECLARE @sql NVARCHAR(MAX) = N'';

    SELECT @sql += N'ALTER ROLE ' + QUOTENAME(r.name) + N' DROP MEMBER [WADNRGeo]; PRINT ''Removed WADNRGeo from ' + r.name + N''';'
    FROM sys.database_role_members rm
    JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
    WHERE rm.member_principal_id = DATABASE_PRINCIPAL_ID(N'WADNRGeo')
      AND r.name <> N'GeoServerReader';

    EXEC sys.sp_executesql @sql;
END
GO
