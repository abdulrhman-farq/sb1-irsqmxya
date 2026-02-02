/*
  # Hierarchical Category System
  
  ## Overview
  Implements a 5-level hierarchical category structure to support the comprehensive
  category taxonomy with Korean, English, and Arabic translations.
  
  ## Category Levels
  1. **Level 1** - Top level (e.g., Health & Medical, Shopping & Distribution)
  2. **Level 2** - Second level (e.g., Hospital, Pharmacy)
  3. **Level 3** - Third level (e.g., Hospitals and Clinics)
  4. **Level 4** - Fourth level (e.g., Family Medicine, Pediatrics)
  5. **Level 5** - Fifth level (leaf categories)
  
  ## Changes
  1. Drop and recreate poi_categories table with hierarchical structure
  2. Add parent_id for self-referencing relationships
  3. Add level field (1-5)
  4. Add Korean name field
  5. Remove icon and color fields (can be added at display layer)
  6. Remove form_schema (will be handled separately)
  7. Create indexes for efficient querying
  8. Add helper functions for category path retrieval
  
  ## Fields
  - `id` - UUID primary key
  - `parent_id` - Reference to parent category (NULL for level 1)
  - `level` - Category level (1-5)
  - `name_kr` - Korean name
  - `name_en` - English name
  - `name_ar` - Arabic name
  - `slug` - URL-friendly identifier
  - `description` - Optional description
  - `is_active` - Whether category is active
  - `sort_order` - Display order within same parent
  - `created_at` - Timestamp
  - `updated_at` - Timestamp
*/

-- Drop existing poi_categories table
DROP TABLE IF EXISTS poi_categories CASCADE;

-- Create hierarchical category structure
CREATE TABLE poi_categories (
  id uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
  parent_id uuid REFERENCES poi_categories(id) ON DELETE CASCADE,
  level integer NOT NULL CHECK (level >= 1 AND level <= 5),
  
  -- Multilingual names
  name_kr text NOT NULL,
  name_en text NOT NULL,
  name_ar text NOT NULL,
  
  -- Metadata
  slug text NOT NULL,
  description text,
  is_active boolean NOT NULL DEFAULT true,
  sort_order integer NOT NULL DEFAULT 0,
  
  -- Timestamps
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  
  -- Constraints
  CONSTRAINT valid_parent_level CHECK (
    (level = 1 AND parent_id IS NULL) OR
    (level > 1 AND parent_id IS NOT NULL)
  )
);

-- Create indexes for performance
CREATE INDEX idx_poi_categories_parent_id ON poi_categories(parent_id);
CREATE INDEX idx_poi_categories_level ON poi_categories(level);
CREATE INDEX idx_poi_categories_slug ON poi_categories(slug);
CREATE INDEX idx_poi_categories_is_active ON poi_categories(is_active);
CREATE INDEX idx_poi_categories_sort_order ON poi_categories(sort_order);
CREATE UNIQUE INDEX idx_poi_categories_slug_unique ON poi_categories(slug);

-- Enable RLS
ALTER TABLE poi_categories ENABLE ROW LEVEL SECURITY;

-- RLS Policies - Categories are publicly readable
CREATE POLICY "Anyone can view active categories"
  ON poi_categories FOR SELECT
  USING (is_active = true);

CREATE POLICY "Authenticated users can view all categories"
  ON poi_categories FOR SELECT
  TO authenticated
  USING (true);

-- Trigger for updated_at
CREATE OR REPLACE FUNCTION update_poi_categories_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER poi_categories_updated_at_trigger
  BEFORE UPDATE ON poi_categories
  FOR EACH ROW
  EXECUTE FUNCTION update_poi_categories_updated_at();

-- Helper function to get full category path
CREATE OR REPLACE FUNCTION get_category_path(category_id uuid)
RETURNS TABLE (
  id uuid,
  level integer,
  name_kr text,
  name_en text,
  name_ar text
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE category_path AS (
    -- Base case: start with the given category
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
    
    -- Recursive case: get parent categories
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

-- Helper function to get all child categories (descendants)
CREATE OR REPLACE FUNCTION get_category_descendants(category_id uuid)
RETURNS TABLE (
  id uuid,
  level integer,
  name_kr text,
  name_en text,
  name_ar text
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE category_tree AS (
    -- Base case: start with the given category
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
    
    -- Recursive case: get child categories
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

-- Function to get immediate children of a category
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
AS $$
BEGIN
  IF category_id IS NULL THEN
    -- Get all level 1 categories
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
    -- Get children of the specified category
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

-- Add comments for documentation
COMMENT ON TABLE poi_categories IS 'Hierarchical category structure supporting 5 levels with Korean, English, and Arabic translations';
COMMENT ON COLUMN poi_categories.parent_id IS 'Reference to parent category (NULL for level 1 categories)';
COMMENT ON COLUMN poi_categories.level IS 'Category level (1-5), where 1 is top level';
COMMENT ON COLUMN poi_categories.name_kr IS 'Category name in Korean';
COMMENT ON COLUMN poi_categories.name_en IS 'Category name in English';
COMMENT ON COLUMN poi_categories.name_ar IS 'Category name in Arabic';
COMMENT ON COLUMN poi_categories.slug IS 'URL-friendly unique identifier';
COMMENT ON COLUMN poi_categories.sort_order IS 'Display order within same parent level';

-- Update POIs table to ensure category_id references the new structure
-- Note: Existing POIs will need their category_id updated to reference leaf categories
ALTER TABLE pois DROP CONSTRAINT IF EXISTS pois_category_id_fkey;
ALTER TABLE pois 
  ADD CONSTRAINT pois_category_id_fkey 
  FOREIGN KEY (category_id) 
  REFERENCES poi_categories(id) 
  ON DELETE RESTRICT;
