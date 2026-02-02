/*
  # Spatial Query Functions
  
  ## Overview
  This migration adds PostgreSQL functions for efficient spatial queries using PostGIS.
  
  ## New Functions
  
  ### 1. `find_nearby_pois`
  Finds POIs within a specified radius of a given point using ST_DWithin
  - Parameters:
    - `lat` (numeric) - Latitude of search center
    - `lng` (numeric) - Longitude of search center
    - `radius` (integer) - Search radius in meters
  - Returns: Table of POIs with distance_meters calculated
  - Uses spatial index for optimal performance
  
  ### 2. `update_poi_confidence_scores`
  Batch updates confidence scores for all POIs based on last_confirmed_at
  - Called by CRON or manually by auditors
  - Updates confidence_score column for all POIs
  
  ## Performance
  - Uses GIST index on location column for fast spatial queries
  - Returns results ordered by distance (closest first)
*/

-- Function to find nearby POIs using PostGIS ST_DWithin
CREATE OR REPLACE FUNCTION find_nearby_pois(
  lat numeric,
  lng numeric,
  radius integer DEFAULT 1000
)
RETURNS TABLE (
  id uuid,
  category_id uuid,
  name text,
  name_ar text,
  short_address_code text,
  description text,
  latitude numeric,
  longitude numeric,
  attributes jsonb,
  photos jsonb,
  surveyor_id uuid,
  status text,
  confidence_score integer,
  last_confirmed_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  distance_meters numeric
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id,
    p.category_id,
    p.name,
    p.name_ar,
    p.short_address_code,
    p.description,
    p.latitude,
    p.longitude,
    p.attributes,
    p.photos,
    p.surveyor_id,
    p.status,
    p.confidence_score,
    p.last_confirmed_at,
    p.created_at,
    p.updated_at,
    ST_Distance(
      p.location::geography,
      ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography
    ) as distance_meters
  FROM pois p
  WHERE ST_DWithin(
    p.location::geography,
    ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography,
    radius
  )
  ORDER BY distance_meters;
END;
$$ LANGUAGE plpgsql STABLE;

-- Function to batch update confidence scores
CREATE OR REPLACE FUNCTION update_poi_confidence_scores()
RETURNS integer AS $$
DECLARE
  updated_count integer;
BEGIN
  UPDATE pois
  SET confidence_score = calculate_confidence_score(last_confirmed_at)
  WHERE confidence_score != calculate_confidence_score(last_confirmed_at);
  
  GET DIAGNOSTICS updated_count = ROW_COUNT;
  RETURN updated_count;
END;
$$ LANGUAGE plpgsql;

-- Function to get stale POIs (over 90 days old)
CREATE OR REPLACE FUNCTION get_stale_pois()
RETURNS TABLE (
  id uuid,
  name text,
  latitude numeric,
  longitude numeric,
  days_since_confirmed integer,
  confidence_score integer
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id,
    p.name,
    p.latitude,
    p.longitude,
    EXTRACT(DAY FROM (now() - p.last_confirmed_at))::integer as days_since_confirmed,
    p.confidence_score
  FROM pois p
  WHERE p.last_confirmed_at < (now() - interval '90 days')
  ORDER BY p.last_confirmed_at ASC;
END;
$$ LANGUAGE plpgsql STABLE;

-- Function to get POI statistics by category
CREATE OR REPLACE FUNCTION get_poi_statistics()
RETURNS TABLE (
  category_name text,
  total_count bigint,
  fresh_count bigint,
  stale_count bigint,
  avg_confidence numeric
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    c.name as category_name,
    COUNT(p.id) as total_count,
    COUNT(p.id) FILTER (WHERE p.last_confirmed_at >= (now() - interval '90 days')) as fresh_count,
    COUNT(p.id) FILTER (WHERE p.last_confirmed_at < (now() - interval '90 days')) as stale_count,
    ROUND(AVG(p.confidence_score), 2) as avg_confidence
  FROM poi_categories c
  LEFT JOIN pois p ON p.category_id = c.id
  GROUP BY c.id, c.name
  ORDER BY c.name;
END;
$$ LANGUAGE plpgsql STABLE;