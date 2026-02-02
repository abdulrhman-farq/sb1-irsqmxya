/*
  # Add Subcategory Field to POIs
  
  ## Overview
  Updates the pois table to include a subcategory field to match the Excel import schema.
  
  ## Changes
  1. Add subcategory column to pois table
  2. Update TypeScript-compatible structure
  
  ## Fields
  - `subcategory` (text, nullable) - Subcategory classification for POI
  
  ## Notes
  - Subcategory is optional and provides additional classification detail
  - Examples: For Restaurant category, subcategory might be "Fast Food", "Fine Dining", etc.
*/

-- Add subcategory column to pois table
ALTER TABLE pois 
ADD COLUMN IF NOT EXISTS subcategory text;

COMMENT ON COLUMN pois.subcategory IS 'Optional subcategory for additional classification detail';

-- Update the create_poi_with_location function to support subcategory
CREATE OR REPLACE FUNCTION create_poi_with_location(
  p_name text,
  p_description text,
  p_category_id uuid,
  p_lat double precision,
  p_lng double precision,
  p_surveyor_id uuid,
  p_status text DEFAULT 'submitted',
  p_subcategory text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  new_poi_id uuid;
BEGIN
  INSERT INTO pois (
    name,
    description,
    category_id,
    location,
    latitude,
    longitude,
    surveyor_id,
    status,
    confidence_score,
    last_confirmed_at,
    subcategory
  ) VALUES (
    p_name,
    p_description,
    p_category_id,
    ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography,
    p_lat,
    p_lng,
    p_surveyor_id,
    p_status,
    CASE 
      WHEN p_status = 'verified' THEN 100
      WHEN p_status = 'submitted' THEN 75
      ELSE 50
    END,
    CASE 
      WHEN p_status = 'verified' THEN now()
      ELSE NULL
    END,
    p_subcategory
  )
  RETURNING id INTO new_poi_id;
  
  RETURN new_poi_id;
END;
$$;
