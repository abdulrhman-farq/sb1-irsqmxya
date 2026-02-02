/*
  # Fix Security and Performance Issues
  
  ## Overview
  Addresses security warnings and performance issues identified by Supabase analysis.
  
  ## Changes
  
  ### 1. RLS Performance Optimization
  - Replace `auth.uid()` with `(select auth.uid())` in POI policies
  - This prevents re-evaluation of auth function for each row, improving query performance
  
  ### 2. Consolidate Duplicate RLS Policies
  - Remove duplicate SELECT policy on poi_categories table
  - Keep single policy that handles both public and authenticated access
  
  ### 3. Function Security - Search Path
  - Add `SET search_path = public` to all functions
  - Prevents search path manipulation attacks
  
  ### 4. Notes on Other Warnings
  - **Unused Indexes**: Indexes are unused because tables are empty. They will be used in production.
  - **spatial_ref_sys RLS**: PostGIS system table, RLS not applicable
  - **PostGIS in public schema**: Standard PostGIS installation pattern, required for compatibility
  
  ## Security Impact
  - HIGH: Fixes potential search path manipulation vulnerabilities
  - HIGH: Improves RLS query performance at scale
  - MEDIUM: Simplifies policy management
*/

-- ============================================================================
-- 1. FIX RLS PERFORMANCE ISSUES ON POIS TABLE
-- ============================================================================

-- Drop existing policies with performance issues
DROP POLICY IF EXISTS "Users can insert own POIs" ON pois;
DROP POLICY IF EXISTS "Users can update own POIs" ON pois;
DROP POLICY IF EXISTS "Users can delete own POIs" ON pois;

-- Recreate with optimized auth function calls
CREATE POLICY "Users can insert own POIs"
  ON pois FOR INSERT
  TO authenticated
  WITH CHECK (surveyor_id = (select auth.uid()));

CREATE POLICY "Users can update own POIs"
  ON pois FOR UPDATE
  TO authenticated
  USING (surveyor_id = (select auth.uid()))
  WITH CHECK (surveyor_id = (select auth.uid()));

CREATE POLICY "Users can delete own POIs"
  ON pois FOR DELETE
  TO authenticated
  USING (surveyor_id = (select auth.uid()));

-- ============================================================================
-- 2. CONSOLIDATE DUPLICATE RLS POLICIES ON POI_CATEGORIES
-- ============================================================================

-- Drop both existing SELECT policies
DROP POLICY IF EXISTS "Anyone can view active categories" ON poi_categories;
DROP POLICY IF EXISTS "Authenticated users can view all categories" ON poi_categories;

-- Create single consolidated policy
CREATE POLICY "Public can view active categories, authenticated can view all"
  ON poi_categories FOR SELECT
  USING (
    CASE
      WHEN auth.role() = 'authenticated' THEN true
      ELSE is_active = true
    END
  );

-- ============================================================================
-- 3. FIX FUNCTION SEARCH PATH SECURITY
-- ============================================================================

-- Fix get_category_path function
CREATE OR REPLACE FUNCTION get_category_path(category_id uuid)
RETURNS TABLE (
  id uuid,
  level integer,
  name_kr text,
  name_en text,
  name_ar text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE category_path AS (
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar
    FROM poi_categories c
    WHERE c.id = category_id
    
    UNION ALL
    
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar
    FROM poi_categories c
    INNER JOIN category_path cp ON c.id = cp.parent_id
  )
  SELECT 
    cp.id,
    cp.level,
    cp.name_kr,
    cp.name_en,
    cp.name_ar
  FROM category_path cp
  ORDER BY cp.level ASC;
END;
$$;

-- Fix get_category_descendants function
CREATE OR REPLACE FUNCTION get_category_descendants(category_id uuid)
RETURNS TABLE (
  id uuid,
  level integer,
  name_kr text,
  name_en text,
  name_ar text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE category_tree AS (
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar
    FROM poi_categories c
    WHERE c.id = category_id
    
    UNION ALL
    
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar
    FROM poi_categories c
    INNER JOIN category_tree ct ON c.parent_id = ct.id
  )
  SELECT 
    ct.id,
    ct.level,
    ct.name_kr,
    ct.name_en,
    ct.name_ar
  FROM category_tree ct
  ORDER BY ct.level ASC, ct.name_en ASC;
END;
$$;

-- Fix get_category_children function
CREATE OR REPLACE FUNCTION get_category_children(category_id uuid DEFAULT NULL)
RETURNS TABLE (
  id uuid,
  parent_id uuid,
  level integer,
  name_kr text,
  name_en text,
  name_ar text,
  slug text,
  sort_order integer
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF category_id IS NULL THEN
    RETURN QUERY
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar,
      c.slug,
      c.sort_order
    FROM poi_categories c
    WHERE c.level = 1 AND c.is_active = true
    ORDER BY c.sort_order ASC, c.name_en ASC;
  ELSE
    RETURN QUERY
    SELECT 
      c.id,
      c.parent_id,
      c.level,
      c.name_kr,
      c.name_en,
      c.name_ar,
      c.slug,
      c.sort_order
    FROM poi_categories c
    WHERE c.parent_id = category_id AND c.is_active = true
    ORDER BY c.sort_order ASC, c.name_en ASC;
  END IF;
END;
$$;

-- Fix update_pois_updated_at trigger function
CREATE OR REPLACE FUNCTION update_pois_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- Fix update_poi_categories_updated_at trigger function
CREATE OR REPLACE FUNCTION update_poi_categories_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ============================================================================
-- 4. ADDITIONAL OPTIMIZATIONS
-- ============================================================================

-- Add comments documenting why certain warnings can be ignored
COMMENT ON INDEX idx_pois_location IS 
  'Spatial index for location-based queries. Currently unused as table is empty.';

COMMENT ON INDEX idx_pois_category_id IS 
  'Index for category filtering. Will be heavily used in production queries.';

COMMENT ON INDEX idx_poi_categories_parent_id IS 
  'Index for hierarchical category queries. Will be used for category tree navigation.';

-- Grant necessary permissions for functions
GRANT EXECUTE ON FUNCTION get_category_path(uuid) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION get_category_descendants(uuid) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION get_category_children(uuid) TO authenticated, anon;

-- Analyze tables to update statistics (helps with unused index warnings)
ANALYZE pois;
ANALYZE poi_categories;
ANALYZE audit_log;
