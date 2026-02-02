/*
  # Complete Fresh Database Setup for Riyadh Geodirectory
  
  ## Overview
  Complete database reset and fresh setup with all tables, RLS policies, functions, and sample data.
  
  ## Changes
  1. Drops all existing tables and recreates them
  2. Sets up PostGIS for geospatial data
  3. Creates RLS policies for security
  4. Adds helper functions for POI management
  5. Inserts 14 POI categories with Arabic translations
*/

-- Drop existing tables CASCADE
DROP TABLE IF EXISTS audit_log CASCADE;
DROP TABLE IF EXISTS survey_logs CASCADE;
DROP TABLE IF EXISTS pois CASCADE;
DROP TABLE IF EXISTS surveyors CASCADE;
DROP TABLE IF EXISTS poi_categories CASCADE;
DROP TABLE IF EXISTS user_profiles CASCADE;
DROP TABLE IF EXISTS territories CASCADE;

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create user_profiles
CREATE TABLE user_profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  full_name text NOT NULL,
  role text NOT NULL CHECK (role IN ('surveyor', 'auditor')),
  created_at timestamptz DEFAULT now() NOT NULL,
  updated_at timestamptz DEFAULT now() NOT NULL
);

ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

-- Create poi_categories
CREATE TABLE poi_categories (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  name text NOT NULL UNIQUE,
  name_ar text NOT NULL,
  icon text NOT NULL DEFAULT 'map-pin',
  color text NOT NULL DEFAULT '#3b82f6',
  form_schema jsonb DEFAULT '[]'::jsonb NOT NULL,
  created_at timestamptz DEFAULT now() NOT NULL
);

ALTER TABLE poi_categories ENABLE ROW LEVEL SECURITY;

-- Create pois
CREATE TABLE pois (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  category_id uuid NOT NULL REFERENCES poi_categories(id) ON DELETE RESTRICT,
  name text NOT NULL,
  name_ar text,
  short_address_code text,
  description text DEFAULT '' NOT NULL,
  location geography(POINT, 4326) NOT NULL,
  latitude numeric NOT NULL,
  longitude numeric NOT NULL,
  attributes jsonb DEFAULT '{}'::jsonb NOT NULL,
  photos jsonb DEFAULT '[]'::jsonb NOT NULL,
  surveyor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'submitted', 'verified', 'archived')),
  confidence_score integer DEFAULT 100 NOT NULL CHECK (confidence_score >= 0 AND confidence_score <= 100),
  last_confirmed_at timestamptz DEFAULT now() NOT NULL,
  created_at timestamptz DEFAULT now() NOT NULL,
  updated_at timestamptz DEFAULT now() NOT NULL,
  CONSTRAINT valid_short_address CHECK (short_address_code IS NULL OR short_address_code ~ '^[A-Z]{4}[0-9]{4}$'),
  CONSTRAINT valid_riyadh_bounds CHECK (
    latitude BETWEEN 24.0 AND 25.0 AND
    longitude BETWEEN 46.0 AND 47.0
  )
);

ALTER TABLE pois ENABLE ROW LEVEL SECURITY;

CREATE INDEX idx_poi_location ON pois USING GIST(location);
CREATE INDEX idx_poi_category ON pois(category_id);
CREATE INDEX idx_poi_surveyor ON pois(surveyor_id);
CREATE INDEX idx_poi_status ON pois(status);
CREATE INDEX idx_poi_last_confirmed ON pois(last_confirmed_at);

-- Create audit_log
CREATE TABLE audit_log (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  poi_id uuid REFERENCES pois(id) ON DELETE CASCADE,
  action text NOT NULL CHECK (action IN ('created', 'updated', 'deleted', 'verified')),
  actor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  before_state jsonb,
  after_state jsonb,
  changes jsonb,
  reason text,
  ip_address text,
  user_agent text,
  created_at timestamptz DEFAULT now() NOT NULL
);

ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;

CREATE INDEX idx_audit_poi ON audit_log(poi_id);
CREATE INDEX idx_audit_actor ON audit_log(actor_id);
CREATE INDEX idx_audit_created ON audit_log(created_at DESC);

-- RLS Policies
CREATE POLICY "Users can view all profiles"
  ON user_profiles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can update own profile"
  ON user_profiles FOR UPDATE
  TO authenticated
  USING (id = (select auth.uid()))
  WITH CHECK (id = (select auth.uid()));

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
      WHERE id = (select auth.uid())
      AND role = 'auditor'
    )
  );

CREATE POLICY "Users can view all POIs"
  ON pois FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Surveyors and auditors can create POIs"
  ON pois FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role IN ('surveyor', 'auditor')
    )
  );

CREATE POLICY "Surveyors can update own POIs"
  ON pois FOR UPDATE
  TO authenticated
  USING (
    surveyor_id = (select auth.uid())
    AND EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role = 'surveyor'
    )
  )
  WITH CHECK (surveyor_id = (select auth.uid()));

CREATE POLICY "Auditors can update any POI"
  ON pois FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role = 'auditor'
    )
  );

CREATE POLICY "Auditors can delete POIs"
  ON pois FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role = 'auditor'
    )
  );

CREATE POLICY "Auditors can view all audit logs"
  ON audit_log FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role = 'auditor'
    )
  );

CREATE POLICY "System can create audit logs"
  ON audit_log FOR INSERT
  TO authenticated
  WITH CHECK (
    actor_id = (select auth.uid())
    OR EXISTS (
      SELECT 1 FROM user_profiles
      WHERE id = (select auth.uid())
      AND role IN ('surveyor', 'auditor')
    )
  );

-- Functions
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER update_pois_updated_at
  BEFORE UPDATE ON pois
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_user_profiles_updated_at
  BEFORE UPDATE ON user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE OR REPLACE FUNCTION log_poi_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO audit_log (poi_id, action, actor_id, before_state, after_state, changes)
    VALUES (NEW.id, 'created', NEW.surveyor_id, NULL, to_jsonb(NEW), jsonb_build_object('created', true));
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO audit_log (poi_id, action, actor_id, before_state, after_state, changes)
    VALUES (NEW.id, 'updated', (select auth.uid()), to_jsonb(OLD), to_jsonb(NEW),
      (SELECT jsonb_object_agg(key, jsonb_build_object('old', old_val, 'new', new_val))
       FROM (SELECT key, to_jsonb(OLD) -> key AS old_val, to_jsonb(NEW) -> key AS new_val
             FROM jsonb_object_keys(to_jsonb(NEW)) AS key
             WHERE to_jsonb(OLD) -> key IS DISTINCT FROM to_jsonb(NEW) -> key) changes));
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO audit_log (poi_id, action, actor_id, before_state, after_state, changes)
    VALUES (OLD.id, 'deleted', (select auth.uid()), to_jsonb(OLD), NULL, jsonb_build_object('deleted', true));
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER audit_poi_changes
  AFTER INSERT OR UPDATE OR DELETE ON pois
  FOR EACH ROW
  EXECUTE FUNCTION log_poi_changes();

CREATE OR REPLACE FUNCTION find_nearby_pois(
  lat numeric,
  lng numeric,
  radius_meters integer DEFAULT 1000
)
RETURNS TABLE (
  id uuid, category_id uuid, name text, name_ar text, short_address_code text,
  description text, latitude numeric, longitude numeric, attributes jsonb, photos jsonb,
  surveyor_id uuid, status text, confidence_score integer, last_confirmed_at timestamptz,
  created_at timestamptz, updated_at timestamptz, distance_meters numeric
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.category_id, p.name, p.name_ar, p.short_address_code, p.description,
         p.latitude, p.longitude, p.attributes, p.photos, p.surveyor_id, p.status,
         p.confidence_score, p.last_confirmed_at, p.created_at, p.updated_at,
         ST_Distance(p.location::geography, ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography) as distance_meters
  FROM pois p
  WHERE ST_DWithin(p.location::geography, ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography, radius_meters)
  ORDER BY distance_meters;
END;
$$;

CREATE OR REPLACE FUNCTION get_poi_statistics()
RETURNS TABLE (
  total_pois bigint, verified_pois bigint, submitted_pois bigint,
  archived_pois bigint, avg_confidence_score numeric
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN QUERY
  SELECT COUNT(*) as total_pois,
         COUNT(*) FILTER (WHERE status = 'verified') as verified_pois,
         COUNT(*) FILTER (WHERE status = 'submitted') as submitted_pois,
         COUNT(*) FILTER (WHERE status = 'archived') as archived_pois,
         ROUND(AVG(confidence_score), 2) as avg_confidence_score
  FROM pois;
END;
$$;

CREATE OR REPLACE FUNCTION get_stale_pois(days_threshold integer DEFAULT 90)
RETURNS TABLE (
  poi_id uuid, poi_name text, last_confirmed timestamptz, days_since_confirmation integer
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.name, p.last_confirmed_at,
         EXTRACT(DAY FROM (now() - p.last_confirmed_at))::integer
  FROM pois p
  WHERE p.last_confirmed_at < (now() - (days_threshold || ' days')::interval)
  AND p.status != 'archived'
  ORDER BY p.last_confirmed_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION create_poi_with_location(
  p_name text, p_description text, p_category_id uuid,
  p_lat double precision, p_lng double precision,
  p_surveyor_id uuid, p_status text DEFAULT 'submitted'
)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
DECLARE
  new_poi_id uuid;
BEGIN
  INSERT INTO pois (name, description, category_id, location, latitude, longitude, surveyor_id, status, confidence_score, last_confirmed_at)
  VALUES (p_name, p_description, p_category_id,
          ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography,
          p_lat, p_lng, p_surveyor_id, p_status,
          CASE WHEN p_status = 'verified' THEN 100 WHEN p_status = 'submitted' THEN 75 ELSE 50 END,
          CASE WHEN p_status = 'verified' THEN now() ELSE NULL END)
  RETURNING id INTO new_poi_id;
  RETURN new_poi_id;
END;
$$;

-- Insert POI Categories
INSERT INTO poi_categories (name, name_ar, icon, color, form_schema) VALUES
  ('Mosque', 'مسجد', 'building', '#10b981', '[{"name": "prayer_capacity", "type": "integer", "label": "Prayer Capacity"},{"name": "has_parking", "type": "boolean", "label": "Has Parking"}]'::jsonb),
  ('Restaurant', 'مطعم', 'utensils', '#ef4444', '[{"name": "cuisine_type", "type": "select", "label": "Cuisine Type", "options": ["Saudi", "International"]},{"name": "price_range", "type": "select", "label": "Price Range", "options": ["$", "$$", "$$$"]}]'::jsonb),
  ('Hospital', 'مستشفى', 'hospital', '#3b82f6', '[{"name": "hospital_type", "type": "select", "label": "Type", "options": ["Public", "Private"]},{"name": "emergency_services", "type": "boolean", "label": "24/7 Emergency"}]'::jsonb),
  ('School', 'مدرسة', 'school', '#f59e0b', '[{"name": "education_level", "type": "select", "label": "Level", "options": ["Elementary", "Middle", "High School"]},{"name": "student_capacity", "type": "integer", "label": "Capacity"}]'::jsonb),
  ('Shopping Mall', 'مول تجاري', 'shopping-bag', '#8b5cf6', '[{"name": "number_of_stores", "type": "integer", "label": "Number of Stores"},{"name": "has_cinema", "type": "boolean", "label": "Has Cinema"}]'::jsonb),
  ('Gas Station', 'محطة وقود', 'fuel', '#6366f1', '[{"name": "24_hour", "type": "boolean", "label": "24 Hour Service"},{"name": "has_car_wash", "type": "boolean", "label": "Has Car Wash"}]'::jsonb),
  ('Park', 'حديقة', 'trees', '#22c55e', '[{"name": "area_sqm", "type": "integer", "label": "Area (sqm)"},{"name": "has_playground", "type": "boolean", "label": "Has Playground"}]'::jsonb),
  ('Bank', 'بنك', 'landmark', '#0ea5e9', '[{"name": "bank_name", "type": "text", "label": "Bank Name"},{"name": "has_atm", "type": "boolean", "label": "Has ATM"}]'::jsonb),
  ('Pharmacy', 'صيدلية', 'cross', '#ec4899', '[{"name": "24_hour", "type": "boolean", "label": "24 Hour Service"}]'::jsonb),
  ('Supermarket', 'سوبر ماركت', 'shopping-cart', '#f97316', '[{"name": "store_chain", "type": "text", "label": "Store Chain"},{"name": "has_parking", "type": "boolean", "label": "Has Parking"}]'::jsonb),
  ('Cafe', 'مقهى', 'coffee', '#84cc16', '[{"name": "seating_capacity", "type": "integer", "label": "Seating Capacity"},{"name": "has_wifi", "type": "boolean", "label": "Has WiFi"}]'::jsonb),
  ('Government Office', 'مكتب حكومي', 'building-2', '#64748b', '[{"name": "department", "type": "text", "label": "Department Name"}]'::jsonb),
  ('Clinic', 'عيادة', 'stethoscope', '#06b6d4', '[{"name": "specialization", "type": "text", "label": "Specialization"}]'::jsonb),
  ('Hotel', 'فندق', 'hotel', '#a855f7', '[{"name": "star_rating", "type": "select", "label": "Star Rating", "options": ["1", "2", "3", "4", "5"]},{"name": "number_of_rooms", "type": "integer", "label": "Number of Rooms"}]'::jsonb);
