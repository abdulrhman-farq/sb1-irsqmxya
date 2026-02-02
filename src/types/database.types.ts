export type UserRole = 'surveyor' | 'auditor';

export type POIStatus = 'draft' | 'submitted' | 'verified' | 'rejected' | 'flagged';

export type CompanyStatus = 'Open' | 'Closed' | 'Temporary Closed';

export type AuditAction = 'created' | 'updated' | 'deleted' | 'verified';

export interface UserProfile {
  id: string;
  email: string;
  full_name: string;
  role: UserRole;
  created_at: string;
  updated_at: string;
}

export interface POICategory {
  id: string;
  parent_id: string | null;
  level: 1 | 2 | 3 | 4 | 5;
  name_kr: string;
  name_en: string;
  name_ar: string;
  slug: string;
  description?: string;
  is_active: boolean;
  sort_order: number;
  created_at: string;
  updated_at: string;
}

export interface CategoryPath {
  id: string;
  level: number;
  name_kr: string;
  name_en: string;
  name_ar: string;
}

export interface CategoryWithChildren extends POICategory {
  children?: CategoryWithChildren[];
}

export interface Photo {
  url: string;
  caption?: string;
  uploaded_at: string;
}

export interface WorkingHours {
  [day: string]: {
    open: string;
    close: string;
  };
}

export interface BreakTime {
  [day: string]: {
    start: string;
    end: string;
  };
}

export interface POI {
  id: string;

  // Core Identity (Required)
  name_ar: string;
  name_en: string;
  legal_name: string;
  category_id: string;
  category: string;
  secondary_category: string;
  company_status: CompanyStatus;

  // Operating Hours (Required)
  working_days: string;
  working_hours: WorkingHours;
  break_time: BreakTime;
  holidays: string[];

  // Location (Required)
  entrance_location: string;
  latitude: number;
  longitude: number;

  // Address Details (Optional)
  building_number?: string;
  floor_number?: string;

  // Contact Information (Optional)
  phone_number?: string;
  website?: string;
  instagram?: string;
  tiktok?: string;
  twitter_x?: string;
  snapchat?: string;
  languages?: string[];

  // Business Details (Optional)
  menu_barcode_url?: string;
  cuisine?: string;
  payment_methods?: string[];
  commercial_license_number?: string;

  // Media (Required: exterior & interior, Optional: menu & video)
  business_exterior_photo: string;
  business_interior_photo: string;
  menu_photo?: string;
  interior_video?: string;

  // Boolean Features - All Categories
  drive_thru: boolean;
  wifi: boolean;
  reservation: boolean;
  pickup_point_exists: boolean;
  children_area: boolean;
  valet_parking: boolean;
  music: boolean;
  has_parking_lot: boolean;
  is_wheelchair_accessible: boolean;

  // Boolean Features - Restaurants/Cafes
  dine_in: boolean;
  only_delivery: boolean;
  shisha: boolean;
  order_from_car: boolean;
  live_sport_broadcasting: boolean;
  has_family_seating: boolean;
  large_groups_can_be_seated: boolean;
  has_waiting_area: boolean;
  has_separate_rooms_for_dining: boolean;
  has_smoking_area: boolean;
  offers_iftar_menu: boolean;
  is_open_during_suhoor: boolean;

  // Boolean Features - Attraction/Landmark
  require_ticket: boolean;
  is_landmark: boolean;
  is_free_entry: boolean;

  // Boolean Features - Mosque
  has_women_only_prayer_room: boolean;
  provides_iftar_tent: boolean;

  // System Fields
  surveyor_id: string;
  status: POIStatus;
  confidence_score: number;
  last_confirmed_at: string | null;
  created_at: string;
  updated_at: string;

  // Relations (populated via joins)
  poi_category?: POICategory;
  surveyor?: UserProfile;
}

export interface AuditLog {
  id: string;
  poi_id: string;
  action: AuditAction;
  actor_id: string;
  before_state?: POI;
  after_state?: POI;
  changes?: Record<string, { old: any; new: any }>;
  reason?: string;
  ip_address?: string;
  user_agent?: string;
  created_at: string;
  poi?: POI;
  actor?: UserProfile;
}

export interface Database {
  public: {
    Tables: {
      user_profiles: {
        Row: UserProfile;
        Insert: Omit<UserProfile, 'id' | 'created_at' | 'updated_at'>;
        Update: Partial<Omit<UserProfile, 'id' | 'created_at' | 'updated_at'>>;
      };
      poi_categories: {
        Row: POICategory;
        Insert: Omit<POICategory, 'id' | 'created_at' | 'updated_at'>;
        Update: Partial<Omit<POICategory, 'id' | 'created_at' | 'updated_at'>>;
      };
      pois: {
        Row: Omit<POI, 'poi_category' | 'surveyor'>;
        Insert: Omit<POI, 'id' | 'created_at' | 'updated_at' | 'poi_category' | 'surveyor' | 'confidence_score' | 'last_confirmed_at'>;
        Update: Partial<Omit<POI, 'id' | 'created_at' | 'updated_at' | 'poi_category' | 'surveyor'>>;
      };
      audit_log: {
        Row: Omit<AuditLog, 'poi' | 'actor'>;
        Insert: Omit<AuditLog, 'id' | 'created_at' | 'poi' | 'actor'>;
        Update: never;
      };
    };
  };
}

export interface GeoJSONPoint {
  type: 'Point';
  coordinates: [number, number];
}

export interface ProximitySearchParams {
  latitude: number;
  longitude: number;
  radius_meters: number;
  category_id?: string;
  status?: POIStatus;
}

export interface ProximityResult extends POI {
  distance_meters: number;
}
