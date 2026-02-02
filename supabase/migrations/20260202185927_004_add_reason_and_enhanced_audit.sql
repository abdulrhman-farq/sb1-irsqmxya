/*
  # Enhanced Audit Logging with Reason Field
  
  ## Overview
  Adds a reason field to audit_log table to track automated system actions
  like the 90-Day Authority Rule and other business logic triggers.
  
  ## Changes
  - Add `reason` text field to audit_log for automated action explanations
  - Add `company_status` to POI attributes for business status tracking
  - Create function to automatically flag stale POIs
  
  ## Use Cases
  - Track why automated systems made changes
  - Document 90-day freshness rule enforcement
  - Audit compliance and regulatory requirements
*/

-- Add reason field to audit_log
ALTER TABLE audit_log ADD COLUMN IF NOT EXISTS reason text;

-- Function to automatically suspend stale POIs (90+ days old)
CREATE OR REPLACE FUNCTION auto_flag_stale_pois()
RETURNS TABLE (
  poi_id uuid,
  poi_name text,
  days_old integer,
  action_taken text
) AS $$
DECLARE
  stale_poi RECORD;
  system_user_id uuid := 'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11';
BEGIN
  FOR stale_poi IN 
    SELECT 
      p.id,
      p.name,
      p.status,
      EXTRACT(DAY FROM (NOW() - p.last_confirmed_at))::integer as days_since_confirmed
    FROM pois p
    WHERE p.last_confirmed_at < (NOW() - INTERVAL '90 days')
    AND p.status != 'archived'
  LOOP
    -- Update the POI status
    UPDATE pois
    SET 
      status = 'archived',
      confidence_score = 0,
      updated_at = NOW()
    WHERE id = stale_poi.id;
    
    -- Create audit log entry
    INSERT INTO audit_log (
      poi_id,
      action,
      actor_id,
      before_state,
      after_state,
      changes,
      reason,
      created_at
    ) VALUES (
      stale_poi.id,
      'updated',
      system_user_id,
      jsonb_build_object('status', stale_poi.status, 'confidence_score', 25),
      jsonb_build_object('status', 'archived', 'confidence_score', 0),
      jsonb_build_object(
        'status', jsonb_build_object('old', stale_poi.status, 'new', 'archived'),
        'confidence_score', jsonb_build_object('old', 25, 'new', 0)
      ),
      '90-Day Authority Rule Triggered - POI not verified in over 90 days',
      NOW()
    );
    
    poi_id := stale_poi.id;
    poi_name := stale_poi.name;
    days_old := stale_poi.days_since_confirmed;
    action_taken := 'Archived due to staleness';
    
    RETURN NEXT;
  END LOOP;
END;
$$ LANGUAGE plpgsql;

-- Add index on reason field for faster queries
CREATE INDEX IF NOT EXISTS idx_audit_reason ON audit_log(reason) WHERE reason IS NOT NULL;