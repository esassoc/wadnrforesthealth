-- Read-only access for the GeoServer SQL account (WADNRGeo), limited to the views GeoServer publishes.
-- The views and the tables they read are all owned by dbo, so SELECT on a view does not require
-- permissions on the underlying tables (ownership chaining). Add a GRANT here for every new vGeoServer view.
CREATE ROLE [GeoServerReader] AUTHORIZATION [dbo];
GO

GRANT SELECT ON [dbo].[vGeoServerCounty] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerDNRUplandRegion] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerFindYourForester] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerPriorityLandscape] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerProjectLocationDetailed] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerProjectLocationSimple] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerProjectTreatmentArea] TO [GeoServerReader];
GO
GRANT SELECT ON [dbo].[vGeoServerWashingtonLegislativeDistrict] TO [GeoServerReader];
GO
