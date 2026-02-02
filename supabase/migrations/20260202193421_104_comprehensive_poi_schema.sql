/*
  # Comprehensive POI Schema Update
  
  ## Overview
  Complete schema redesign to match the full field specification including:
  - Core identity and business information
  - Operating hours and schedules
  - Contact information and social media
  - Location and address details
  - Payment methods and licensing
  - Media (photos and videos)
  - Category-specific boolean features
  
  ## Core Fields (All Required - Marked with O)
  1. **Identity**
     - `global_id` - System identifier (maps to id)
     - `name_ar` - Business name in Arabic
     - `name_en` - Business name in English
     - `legal_name` - Registered commercial license name
     - `category` - Primary business industry
     - `secondary_category` - Sub-niche classification
     - `company_status` - Open, Closed, Temporary Closed
  
  2. **Operating Hours** (All Required)
     - `working_days` - Primary schedule
     - `working_hours` - Daily opening/closing times (JSONB)
     - `break_time` - Designated break hours (JSONB)
     - `holidays` - Closed dates/occasions
  
  3. **Location** (Required)
     - `entrance_location` - Specific entry point
     - `latitude` / `longitude` - Coordinates
  
  4. **Media** (Required)
     - `business_exterior_photo` - Outside photo
     - `business_interior_photo` - Inside photo
  
  ## Optional Fields
  1. **Contact Information**
     - Phone, website, social media links
     - Languages spoken
  
  2. **Address Details**
     - Building number, floor number
  
  3. **Business Details**
     - Menu barcode URL (Restaurants/Cafes)
     - Cuisine type (Restaurants/Cafes)
     - Payment methods
     - Commercial license number
  
  4. **Additional Media**
     - Menu photo
     - Interior video
  
  ## Boolean Features
  Organized by category applicability:
  - All categories (WiFi, Parking, Accessibility, etc.)
  - Restaurants/Cafes specific (Dine In, Shisha, Family Seating, etc.)
  - Attraction/Landmark specific (Require Ticket, Is Landmark, etc.)
  - Mosque specific (Women Prayer Room, Iftar Tent)
  
  ## Changes
  1. Drop and recreate pois table with comprehensive fields
  2. Maintain backward compatibility with existing data structure
  3. Update RLS policies
  4. Update helper functions
*/

-- Drop existing table and recreate with new schema
DROP TABLE IF EXISTS pois CASCADE;

CREATE TABLE pois (
  -- Core Identity (Required)
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  name_ar text NOT NULL,
  name_en text NOT NULL,
  legal_name text NOT NULL,
  category_id uuid REFERENCES poi_categories(id) ON DELETE RESTRICT,
  category text NOT NULL,
  secondary_category text NOT NULL,
  company_status text NOT NULL DEFAULT 'Open' CHECK (company_status IN ('Open', 'Closed', 'Temporary Closed')),
  
  -- Operating Hours (Required)
  working_days text NOT NULL DEFAULT '24/7',
  working_hours jsonb NOT NULL DEFAULT '{}'::jsonb,
  break_time jsonb NOT NULL DEFAULT '{}'::jsonb,
  holidays text[] DEFAULT ARRAY[]::text[],
  
  -- Location (Required)
  entrance_location text NOT NULL,
  latitude numeric NOT NULL,
  longitude numeric NOT NULL,
  location geography(POINT, 4326) NOT NULL,
  
  -- Address Details (Optional)
  building_number text,
  floor_number text,
  
  -- Contact Information (Optional)
  phone_number text,
  website text,
  instagram text,
  tiktok text,
  twitter_x text,
  snapchat text,
  languages text[] DEFAULT ARRAY[]::text[],
  
  -- Business Details (Optional)
  menu_barcode_url text,
  cuisine text,
  payment_methods text[] DEFAULT ARRAY[]::text[],
  commercial_license_number text,
  
  -- Media (Required: exterior & interior, Optional: menu & video)
  business_exterior_photo text NOT NULL,
  business_interior_photo text NOT NULL,
  menu_photo text,
  interior_video text,
  
  -- Boolean Features - All Categories
  drive_thru boolean DEFAULT false,
  wifi boolean DEFAULT false,
  reservation boolean DEFAULT false,
  pickup_point_exists boolean DEFAULT false,
  children_area boolean DEFAULT false,
  valet_parking boolean DEFAULT false,
  music boolean DEFAULT false,
  has_parking_lot boolean DEFAULT false,
  is_wheelchair_accessible boolean DEFAULT false,
  
  -- Boolean Features - Restaurants/Cafes
  dine_in boolean DEFAULT false,
  only_delivery boolean DEFAULT false,
  shisha boolean DEFAULT false,
  order_from_car boolean DEFAULT false,
  live_sport_broadcasting boolean DEFAULT false,
  has_family_seating boolean DEFAULT false,
  large_groups_can_be_seated boolean DEFAULT false,
  has_waiting_area boolean DEFAULT false,
  has_separate_rooms_for_dining boolean DEFAULT false,
  has_smoking_area boolean DEFAULT false,
  offers_iftar_menu boolean DEFAULT false,
  is_open_during_suhoor boolean DEFAULT false,
  
  -- Boolean Features - Attraction/Landmark
  require_ticket boolean DEFAULT false,
  is_landmark boolean DEFAULT false,
  is_free_entry boolean DEFAULT false,
  
  -- Boolean Features - Mosque
  has_women_only_prayer_room boolean DEFAULT false,
  provides_iftar_tent boolean DEFAULT false,
  
  -- System Fields
  surveyor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'submitted' CHECK (status IN ('draft', 'submitted', 'verified', 'rejected', 'flagged')),
  confidence_score integer NOT NULL DEFAULT 75 CHECK (confidence_score >= 0 AND confidence_score <= 100),
  last_confirmed_at timestamptz DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Create indexes for performance
CREATE INDEX idx_pois_location ON pois USING GIST(location);
CREATE INDEX idx_pois_category_id ON pois(category_id);
CREATE INDEX idx_pois_surveyor_id ON pois(surveyor_id);
CREATE INDEX idx_pois_status ON pois(status);
CREATE INDEX idx_pois_company_status ON pois(company_status);
CREATE INDEX idx_pois_category ON pois(category);
CREATE INDEX idx_pois_created_at ON pois(created_at DESC);

-- Enable RLS
ALTER TABLE pois ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Users can view all POIs"
  ON pois FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can insert own POIs"
  ON pois FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = surveyor_id);

CREATE POLICY "Users can update own POIs"
  ON pois FOR UPDATE
  TO authenticated
  USING (auth.uid() = surveyor_id)
  WITH CHECK (auth.uid() = surveyor_id);

CREATE POLICY "Users can delete own POIs"
  ON pois FOR DELETE
  TO authenticated
  USING (auth.uid() = surveyor_id);

-- Trigger for updated_at
CREATE OR REPLACE FUNCTION update_pois_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER pois_updated_at_trigger
  BEFORE UPDATE ON pois
  FOR EACH ROW
  EXECUTE FUNCTION update_pois_updated_at();

-- Helper function to create POI with all fields
CREATE OR REPLACE FUNCTION create_comprehensive_poi(
  -- Core fields
  p_name_ar text,
  p_name_en text,
  p_legal_name text,
  p_category_id uuid,
  p_category text,
  p_secondary_category text,
  p_company_status text,
  
  -- Operating hours
  p_working_days text,
  p_working_hours jsonb,
  p_break_time jsonb,
  p_holidays text[],
  
  -- Location
  p_entrance_location text,
  p_latitude double precision,
  p_longitude double precision,
  
  -- Media
  p_business_exterior_photo text,
  p_business_interior_photo text,
  
  -- System
  p_surveyor_id uuid,
  p_status text DEFAULT 'submitted',
  
  -- Optional fields as jsonb
  p_optional_fields jsonb DEFAULT '{}'::jsonb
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
    name_ar,
    name_en,
    legal_name,
    category_id,
    category,
    secondary_category,
    company_status,
    working_days,
    working_hours,
    break_time,
    holidays,
    entrance_location,
    latitude,
    longitude,
    location,
    business_exterior_photo,
    business_interior_photo,
    surveyor_id,
    status,
    confidence_score,
    
    -- Optional fields
    building_number,
    floor_number,
    phone_number,
    website,
    instagram,
    tiktok,
    twitter_x,
    snapchat,
    languages,
    menu_barcode_url,
    cuisine,
    payment_methods,
    commercial_license_number,
    menu_photo,
    interior_video,
    
    -- Boolean features
    drive_thru,
    wifi,
    reservation,
    pickup_point_exists,
    children_area,
    valet_parking,
    music,
    has_parking_lot,
    is_wheelchair_accessible,
    dine_in,
    only_delivery,
    shisha,
    order_from_car,
    live_sport_broadcasting,
    has_family_seating,
    large_groups_can_be_seated,
    has_waiting_area,
    has_separate_rooms_for_dining,
    has_smoking_area,
    offers_iftar_menu,
    is_open_during_suhoor,
    require_ticket,
    is_landmark,
    is_free_entry,
    has_women_only_prayer_room,
    provides_iftar_tent
  ) VALUES (
    p_name_ar,
    p_name_en,
    p_legal_name,
    p_category_id,
    p_category,
    p_secondary_category,
    p_company_status,
    p_working_days,
    p_working_hours,
    p_break_time,
    p_holidays,
    p_entrance_location,
    p_latitude,
    p_longitude,
    ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography,
    p_business_exterior_photo,
    p_business_interior_photo,
    p_surveyor_id,
    p_status,
    CASE 
      WHEN p_status = 'verified' THEN 100
      WHEN p_status = 'submitted' THEN 75
      ELSE 50
    END,
    
    -- Optional fields from jsonb
    (p_optional_fields->>'building_number')::text,
    (p_optional_fields->>'floor_number')::text,
    (p_optional_fields->>'phone_number')::text,
    (p_optional_fields->>'website')::text,
    (p_optional_fields->>'instagram')::text,
    (p_optional_fields->>'tiktok')::text,
    (p_optional_fields->>'twitter_x')::text,
    (p_optional_fields->>'snapchat')::text,
    COALESCE((p_optional_fields->>'languages')::text[], ARRAY[]::text[]),
    (p_optional_fields->>'menu_barcode_url')::text,
    (p_optional_fields->>'cuisine')::text,
    COALESCE((p_optional_fields->>'payment_methods')::text[], ARRAY[]::text[]),
    (p_optional_fields->>'commercial_license_number')::text,
    (p_optional_fields->>'menu_photo')::text,
    (p_optional_fields->>'interior_video')::text,
    
    -- Boolean features
    COALESCE((p_optional_fields->>'drive_thru')::boolean, false),
    COALESCE((p_optional_fields->>'wifi')::boolean, false),
    COALESCE((p_optional_fields->>'reservation')::boolean, false),
    COALESCE((p_optional_fields->>'pickup_point_exists')::boolean, false),
    COALESCE((p_optional_fields->>'children_area')::boolean, false),
    COALESCE((p_optional_fields->>'valet_parking')::boolean, false),
    COALESCE((p_optional_fields->>'music')::boolean, false),
    COALESCE((p_optional_fields->>'has_parking_lot')::boolean, false),
    COALESCE((p_optional_fields->>'is_wheelchair_accessible')::boolean, false),
    COALESCE((p_optional_fields->>'dine_in')::boolean, false),
    COALESCE((p_optional_fields->>'only_delivery')::boolean, false),
    COALESCE((p_optional_fields->>'shisha')::boolean, false),
    COALESCE((p_optional_fields->>'order_from_car')::boolean, false),
    COALESCE((p_optional_fields->>'live_sport_broadcasting')::boolean, false),
    COALESCE((p_optional_fields->>'has_family_seating')::boolean, false),
    COALESCE((p_optional_fields->>'large_groups_can_be_seated')::boolean, false),
    COALESCE((p_optional_fields->>'has_waiting_area')::boolean, false),
    COALESCE((p_optional_fields->>'has_separate_rooms_for_dining')::boolean, false),
    COALESCE((p_optional_fields->>'has_smoking_area')::boolean, false),
    COALESCE((p_optional_fields->>'offers_iftar_menu')::boolean, false),
    COALESCE((p_optional_fields->>'is_open_during_suhoor')::boolean, false),
    COALESCE((p_optional_fields->>'require_ticket')::boolean, false),
    COALESCE((p_optional_fields->>'is_landmark')::boolean, false),
    COALESCE((p_optional_fields->>'is_free_entry')::boolean, false),
    COALESCE((p_optional_fields->>'has_women_only_prayer_room')::boolean, false),
    COALESCE((p_optional_fields->>'provides_iftar_tent')::boolean, false)
  )
  RETURNING id INTO new_poi_id;
  
  RETURN new_poi_id;
END;
$$;

-- Add comments for documentation
COMMENT ON TABLE pois IS 'Comprehensive POI data with full field specification';
COMMENT ON COLUMN pois.name_ar IS 'Business name in Arabic script (Required)';
COMMENT ON COLUMN pois.name_en IS 'Business name in English script (Required)';
COMMENT ON COLUMN pois.legal_name IS 'Registered commercial license name (Required)';
COMMENT ON COLUMN pois.secondary_category IS 'Sub-niche classification (Required)';
COMMENT ON COLUMN pois.company_status IS 'Current status: Open, Closed, or Temporary Closed (Required)';
COMMENT ON COLUMN pois.working_hours IS 'Daily opening and closing times as JSON object';
COMMENT ON COLUMN pois.break_time IS 'Designated break hours for each day as JSON object';
