/*
  # Initial Schema Setup for Riyadh Geospatial Directory 2026
  
  ## Overview
  This migration establishes the foundation for a geospatial surveying and auditing system
  for Riyadh, Saudi Arabia. It enables field surveyors to collect POI data with GPS coordinates
  and allows auditors to track changes over time.
  
  ## New Tables
  
  ### 1. `user_profiles`
  Extended user information for role-based access control
  - `id` (uuid, FK to auth.users)
  - `email` (text)
  - `full_name` (text)
  - `role` (text) - Either 'surveyor' or 'auditor'
  - `created_at` (timestamptz)
  - `updated_at` (timestamptz)
  
  ### 2. `poi_categories`
  Categories for Points of Interest (e.g., Mosque, Restaurant, Hospital)
  - `id` (uuid, primary key)
  - `name` (text) - Category name in English
  - `name_ar` (text) - Category name in Arabic
  - `icon` (text) - Icon identifier for map markers
  - `color` (text) - Hex color code for map markers
  - `form_schema` (jsonb) - XLSForm-style schema for category-specific fields
  - `created_at` (timestamptz)
  
  ### 3. `pois` (Points of Interest)
  Core table storing geospatial data for surveyed locations
  - `id` (uuid, primary key)
  - `category_id` (uuid, FK to poi_categories)
  - `name` (text) - POI name in English
  - `name_ar` (text) - POI name in Arabic
  - `short_address_code` (text) - National Address System code (format: AAAA9999)
  - `description` (text)
  - `location` (geography) - PostGIS point with SRID 4326
  - `latitude` (numeric)
  - `longitude` (numeric)
  - `attributes` (jsonb) - Category-specific attributes from XLSForm
  - `photos` (jsonb) - Array of photo metadata {url, caption, uploaded_at}
  - `surveyor_id` (uuid, FK to auth.users)
  - `status` (text) - 'draft', 'submitted', 'verified', 'archived'
  - `confidence_score` (integer) - Calculated freshness score (0-100)
  - `last_confirmed_at` (timestamptz) - Last verification timestamp
  - `created_at` (timestamptz)
  - `updated_at` (timestamptz)
  
  ### 4. `audit_log`
  Temporal tracking of all changes to POIs for auditor review
  - `id` (uuid, primary key)
  - `poi_id` (uuid, FK to pois)
  - `action` (text) - 'created', 'updated', 'deleted', 'verified'
  - `actor_id` (uuid, FK to auth.users)
  - `before_state` (jsonb) - Snapshot of data before change
  - `after_state` (jsonb) - Snapshot of data after change
  - `changes` (jsonb) - Diff of specific fields changed
  - `ip_address` (text)
  - `user_agent` (text)
  - `created_at` (timestamptz)
  
  ## Security
  - RLS enabled on all tables
  - Surveyors can create and update their own POIs
  - Auditors have read-only access to all data and full access to audit logs
  - Public users have no access (authenticated only)
  
  ## Spatial Features
  - PostGIS extension enabled for geographic data types
  - Spatial index on pois.location for fast proximity queries
  - Geofence validation for Riyadh boundaries (24.0-25.0 Lat, 46.0-47.0 Lng)
  
  ## Important Notes
  1. The 90-day freshness rule: POIs not confirmed within 90 days should be flagged
  2. National Address validation: short_address_code must match ^[A-Z]{4}[0-9]{4}$
  3. All geographic data uses SRID 4326 (WGS84) for compatibility with Mapbox
*/

-- Enable PostGIS extension
CREATE EXTENSION IF NOT EXISTS postgis;

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create user_profiles table
CREATE TABLE IF NOT EXISTS user_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  full_name text NOT NULL,
  role text NOT NULL CHECK (role IN ('surveyor', 'auditor')),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

-- Create poi_categories table
CREATE TABLE IF NOT EXISTS poi_categories (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  name text NOT NULL UNIQUE,
  name_ar text NOT NULL,
  icon text NOT NULL DEFAULT 'map-pin',
  color text NOT NULL DEFAULT '#3b82f6',
  form_schema jsonb DEFAULT '[]'::jsonb,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE poi_categories ENABLE ROW LEVEL SECURITY;

-- Create pois table with PostGIS geography column
CREATE TABLE IF NOT EXISTS pois (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  category_id uuid NOT NULL REFERENCES poi_categories(id) ON DELETE RESTRICT,
  name text NOT NULL,
  name_ar text,
  short_address_code text,
  description text,
  location geography(POINT, 4326) NOT NULL,
  latitude numeric NOT NULL,
  longitude numeric NOT NULL,
  attributes jsonb DEFAULT '{}'::jsonb,
  photos jsonb DEFAULT '[]'::jsonb,
  surveyor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'submitted', 'verified', 'archived')),
  confidence_score integer DEFAULT 100 CHECK (confidence_score >= 0 AND confidence_score <= 100),
  last_confirmed_at timestamptz DEFAULT now(),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  CONSTRAINT valid_short_address CHECK (short_address_code IS NULL OR short_address_code ~ '^[A-Z]{4}[0-9]{4}$'),
  CONSTRAINT valid_riyadh_bounds CHECK (
    latitude BETWEEN 24.0 AND 25.0 AND
    longitude BETWEEN 46.0 AND 47.0
  )
);

ALTER TABLE pois ENABLE ROW LEVEL SECURITY;

-- Create spatial index on location for fast proximity queries
CREATE INDEX IF NOT EXISTS idx_poi_geom ON pois USING GIST(location);

-- Create indexes for common queries
CREATE INDEX IF NOT EXISTS idx_poi_category ON pois(category_id);
CREATE INDEX IF NOT EXISTS idx_poi_surveyor ON pois(surveyor_id);
CREATE INDEX IF NOT EXISTS idx_poi_status ON pois(status);
CREATE INDEX IF NOT EXISTS idx_poi_last_confirmed ON pois(last_confirmed_at);

-- Create audit_log table
CREATE TABLE IF NOT EXISTS audit_log (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  poi_id uuid REFERENCES pois(id) ON DELETE CASCADE,
  action text NOT NULL CHECK (action IN ('created', 'updated', 'deleted', 'verified')),
  actor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  before_state jsonb,
  after_state jsonb,
  changes jsonb,
  ip_address text,
  user_agent text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;

-- Create index for audit queries
CREATE INDEX IF NOT EXISTS idx_audit_poi ON audit_log(poi_id);
CREATE INDEX IF NOT EXISTS idx_audit_actor ON audit_log(actor_id);
CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_log(created_at DESC);

-- RLS Policies for user_profiles
CREATE POLICY "Users can view all profiles"
  ON user_profiles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can update own profile"
  ON user_profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- RLS Policies for poi_categories
CREATE POLICY "Anyone can view categories"
  ON poi_categories FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Only auditors can manage categories"
  ON poi_categories FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_profiles.id = auth.uid()
      AND user_profiles.role = 'auditor'
    )
  );

-- RLS Policies for pois
CREATE POLICY "Users can view all POIs"
  ON pois FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Surveyors can create POIs"
  ON pois FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_profiles.id = auth.uid()
      AND user_profiles.role = 'surveyor'
    )
    AND surveyor_id = auth.uid()
  );

CREATE POLICY "Surveyors can update own POIs"
  ON pois FOR UPDATE
  TO authenticated
  USING (surveyor_id = auth.uid())
  WITH CHECK (surveyor_id = auth.uid());

CREATE POLICY "Auditors can update any POI"
  ON pois FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_profiles.id = auth.uid()
      AND user_profiles.role = 'auditor'
    )
  );

CREATE POLICY "Auditors can delete POIs"
  ON pois FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_profiles.id = auth.uid()
      AND user_profiles.role = 'auditor'
    )
  );

-- RLS Policies for audit_log
CREATE POLICY "Auditors can view all audit logs"
  ON audit_log FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE user_profiles.id = auth.uid()
      AND user_profiles.role = 'auditor'
    )
  );

CREATE POLICY "System can create audit logs"
  ON audit_log FOR INSERT
  TO authenticated
  WITH CHECK (actor_id = auth.uid());

-- Function to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to update updated_at on pois
CREATE TRIGGER update_pois_updated_at
  BEFORE UPDATE ON pois
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- Trigger to update updated_at on user_profiles
CREATE TRIGGER update_user_profiles_updated_at
  BEFORE UPDATE ON user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- Function to calculate confidence score based on 90-day rule
CREATE OR REPLACE FUNCTION calculate_confidence_score(last_confirmed timestamptz)
RETURNS integer AS $$
DECLARE
  days_since_confirmed integer;
BEGIN
  days_since_confirmed := EXTRACT(DAY FROM (now() - last_confirmed));
  
  IF days_since_confirmed <= 30 THEN
    RETURN 100;
  ELSIF days_since_confirmed <= 60 THEN
    RETURN 75;
  ELSIF days_since_confirmed <= 90 THEN
    RETURN 50;
  ELSE
    RETURN 25;
  END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Function to log changes to audit_log automatically
CREATE OR REPLACE FUNCTION log_poi_changes()
RETURNS TRIGGER AS $$
DECLARE
  changes_json jsonb;
BEGIN
  -- Calculate what changed
  IF TG_OP = 'UPDATE' THEN
    changes_json := jsonb_build_object(
      'name', CASE WHEN OLD.name != NEW.name THEN jsonb_build_object('old', OLD.name, 'new', NEW.name) ELSE NULL END,
      'latitude', CASE WHEN OLD.latitude != NEW.latitude THEN jsonb_build_object('old', OLD.latitude, 'new', NEW.latitude) ELSE NULL END,
      'longitude', CASE WHEN OLD.longitude != NEW.longitude THEN jsonb_build_object('old', OLD.longitude, 'new', NEW.longitude) ELSE NULL END,
      'status', CASE WHEN OLD.status != NEW.status THEN jsonb_build_object('old', OLD.status, 'new', NEW.status) ELSE NULL END
    );
    
    INSERT INTO audit_log (poi_id, action, actor_id, before_state, after_state, changes)
    VALUES (
      NEW.id,
      'updated',
      auth.uid(),
      to_jsonb(OLD),
      to_jsonb(NEW),
      changes_json
    );
  ELSIF TG_OP = 'INSERT' THEN
    INSERT INTO audit_log (poi_id, action, actor_id, after_state)
    VALUES (
      NEW.id,
      'created',
      auth.uid(),
      to_jsonb(NEW)
    );
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO audit_log (poi_id, action, actor_id, before_state)
    VALUES (
      OLD.id,
      'deleted',
      auth.uid(),
      to_jsonb(OLD)
    );
  END IF;
  
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  ELSE
    RETURN NEW;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to automatically log POI changes
CREATE TRIGGER audit_poi_changes
  AFTER INSERT OR UPDATE OR DELETE ON pois
  FOR EACH ROW
  EXECUTE FUNCTION log_poi_changes();

-- Insert default POI categories
INSERT INTO poi_categories (name, name_ar, icon, color, form_schema) VALUES
  ('Mosque', 'مسجد', 'building', '#10b981', '[
    {"name": "prayer_capacity", "type": "integer", "label": "Prayer Capacity"},
    {"name": "has_parking", "type": "boolean", "label": "Has Parking"},
    {"name": "has_ablution", "type": "boolean", "label": "Has Ablution Facilities"},
    {"name": "has_womens_section", "type": "boolean", "label": "Has Women''s Section"}
  ]'::jsonb),
  ('Restaurant', 'مطعم', 'utensils', '#ef4444', '[
    {"name": "cuisine_type", "type": "select", "label": "Cuisine Type", "options": ["Saudi", "International", "Fast Food", "Traditional"]},
    {"name": "price_range", "type": "select", "label": "Price Range", "options": ["$", "$$", "$$$", "$$$$"]},
    {"name": "seating_capacity", "type": "integer", "label": "Seating Capacity"},
    {"name": "has_delivery", "type": "boolean", "label": "Offers Delivery"}
  ]'::jsonb),
  ('Hospital', 'مستشفى', 'hospital', '#3b82f6', '[
    {"name": "hospital_type", "type": "select", "label": "Hospital Type", "options": ["Public", "Private", "Specialized"]},
    {"name": "emergency_services", "type": "boolean", "label": "24/7 Emergency"},
    {"name": "bed_capacity", "type": "integer", "label": "Bed Capacity"},
    {"name": "specializations", "type": "text", "label": "Medical Specializations"}
  ]'::jsonb),
  ('School', 'مدرسة', 'school', '#f59e0b', '[
    {"name": "education_level", "type": "select", "label": "Education Level", "options": ["Elementary", "Middle", "High School", "University"]},
    {"name": "student_capacity", "type": "integer", "label": "Student Capacity"},
    {"name": "gender", "type": "select", "label": "Gender", "options": ["Boys", "Girls", "Mixed"]},
    {"name": "has_playground", "type": "boolean", "label": "Has Playground"}
  ]'::jsonb),
  ('Shopping Mall', 'مول تجاري', 'shopping-bag', '#8b5cf6', '[
    {"name": "number_of_stores", "type": "integer", "label": "Number of Stores"},
    {"name": "has_cinema", "type": "boolean", "label": "Has Cinema"},
    {"name": "has_food_court", "type": "boolean", "label": "Has Food Court"},
    {"name": "parking_spaces", "type": "integer", "label": "Parking Spaces"}
  ]'::jsonb),
  ('Gas Station', 'محطة وقود', 'fuel', '#6366f1', '[
    {"name": "fuel_types", "type": "text", "label": "Fuel Types Available"},
    {"name": "has_convenience_store", "type": "boolean", "label": "Has Convenience Store"},
    {"name": "has_car_wash", "type": "boolean", "label": "Has Car Wash"},
    {"name": "24_hour", "type": "boolean", "label": "24 Hour Service"}
  ]'::jsonb)
ON CONFLICT (name) DO NOTHING;