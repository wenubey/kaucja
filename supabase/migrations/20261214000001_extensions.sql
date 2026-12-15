-- PostGIS goes into extensions, never public, so spatial_ref_sys is not exposed through the Data API.
-- It runs before the default-privilege lockdown so PostGIS keeps its normal grants.
create extension if not exists postgis with schema extensions;
