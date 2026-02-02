# API Documentation

## Overview

The Riyadh Geospatial Directory uses Supabase's auto-generated REST API with PostgREST. All endpoints are secured with Row-Level Security (RLS) policies.

## Authentication

### Base URL
```
https://caqitzukqtcdhebzjhil.supabase.co
```

### Headers
```
Authorization: Bearer <user-jwt-token>
apikey: <supabase-anon-key>
Content-Type: application/json
```

## Endpoints

### User Profiles

#### Get Current User Profile
```http
GET /rest/v1/user_profiles?id=eq.<user-id>
```

**Response**
```json
{
  "id": "uuid",
  "email": "surveyor@example.com",
  "full_name": "Ahmed Al-Rashid",
  "role": "surveyor",
  "created_at": "2026-02-02T10:00:00Z",
  "updated_at": "2026-02-02T10:00:00Z"
}
```

### POI Categories

#### List All Categories
```http
GET /rest/v1/poi_categories
```

**Response**
```json
[
  {
    "id": "uuid",
    "name": "Mosque",
    "name_ar": "مسجد",
    "icon": "building",
    "color": "#10b981",
    "form_schema": [
      {
        "name": "prayer_capacity",
        "type": "integer",
        "label": "Prayer Capacity"
      }
    ],
    "created_at": "2026-02-02T10:00:00Z"
  }
]
```

### Points of Interest (POIs)

#### List POIs
```http
GET /rest/v1/pois?select=*,category:poi_categories(*),surveyor:user_profiles(*)
```

**Query Parameters**
- `category_id=eq.<uuid>` - Filter by category
- `status=eq.verified` - Filter by status
- `order=created_at.desc` - Order results
- `limit=50` - Limit results

**Response**
```json
[
  {
    "id": "uuid",
    "category_id": "uuid",
    "name": "King Fahd Grand Mosque",
    "name_ar": "مسجد الملك فهد الكبير",
    "short_address_code": "RIYD1234",
    "description": "Large mosque in central Riyadh",
    "latitude": 24.7136,
    "longitude": 46.6753,
    "attributes": {
      "prayer_capacity": 500,
      "has_parking": true,
      "has_ablution": true,
      "has_womens_section": true
    },
    "photos": [],
    "surveyor_id": "uuid",
    "status": "verified",
    "confidence_score": 100,
    "last_confirmed_at": "2026-02-02T10:00:00Z",
    "created_at": "2026-02-02T09:00:00Z",
    "updated_at": "2026-02-02T10:00:00Z",
    "category": { "name": "Mosque", "color": "#10b981" },
    "surveyor": { "full_name": "Ahmed Al-Rashid" }
  }
]
```

#### Create POI
```http
POST /rest/v1/pois
```

**Request Body**
```json
{
  "category_id": "uuid",
  "name": "Al-Nakheel Mall",
  "name_ar": "النخيل مول",
  "short_address_code": "RIYD5678",
  "description": "Shopping mall with 100+ stores",
  "latitude": 24.7500,
  "longitude": 46.7000,
  "attributes": {
    "number_of_stores": 120,
    "has_cinema": true,
    "has_food_court": true,
    "parking_spaces": 500
  },
  "photos": [],
  "surveyor_id": "current-user-id",
  "status": "submitted",
  "last_confirmed_at": "2026-02-02T10:00:00Z"
}
```

**Response**
```json
{
  "id": "uuid",
  "message": "POI created successfully"
}
```

#### Update POI
```http
PATCH /rest/v1/pois?id=eq.<poi-id>
```

**Request Body**
```json
{
  "status": "verified",
  "confidence_score": 100,
  "last_confirmed_at": "2026-02-02T11:00:00Z"
}
```

#### Delete POI (Auditors Only)
```http
DELETE /rest/v1/pois?id=eq.<poi-id>
```

### Audit Logs

#### List Audit Logs (Auditors Only)
```http
GET /rest/v1/audit_log?select=*,poi:pois(name),actor:user_profiles(full_name)&order=created_at.desc
```

**Response**
```json
[
  {
    "id": "uuid",
    "poi_id": "uuid",
    "action": "updated",
    "actor_id": "uuid",
    "before_state": { "status": "submitted" },
    "after_state": { "status": "verified" },
    "changes": {
      "status": { "old": "submitted", "new": "verified" }
    },
    "ip_address": "192.168.1.1",
    "user_agent": "Mozilla/5.0...",
    "created_at": "2026-02-02T10:30:00Z",
    "poi": { "name": "King Fahd Grand Mosque" },
    "actor": { "full_name": "Sarah Al-Otaibi" }
  }
]
```

## RPC Functions

### Find Nearby POIs
```http
POST /rest/v1/rpc/find_nearby_pois
```

**Request Body**
```json
{
  "lat": 24.7136,
  "lng": 46.6753,
  "radius": 1000
}
```

**Response**
```json
[
  {
    "id": "uuid",
    "name": "King Fahd Grand Mosque",
    "latitude": 24.7136,
    "longitude": 46.6753,
    "distance_meters": 150.5,
    "...": "other POI fields"
  }
]
```

### Get POI Statistics
```http
POST /rest/v1/rpc/get_poi_statistics
```

**Response**
```json
[
  {
    "category_name": "Mosque",
    "total_count": 145,
    "fresh_count": 120,
    "stale_count": 25,
    "avg_confidence": 87.5
  },
  {
    "category_name": "Restaurant",
    "total_count": 230,
    "fresh_count": 180,
    "stale_count": 50,
    "avg_confidence": 82.3
  }
]
```

### Get Stale POIs
```http
POST /rest/v1/rpc/get_stale_pois
```

**Response**
```json
[
  {
    "id": "uuid",
    "name": "Old Hospital",
    "latitude": 24.7200,
    "longitude": 46.6800,
    "days_since_confirmed": 120,
    "confidence_score": 25
  }
]
```

### Update Confidence Scores
```http
POST /rest/v1/rpc/update_poi_confidence_scores
```

**Response**
```json
{
  "updated_count": 45
}
```

## Real-time Subscriptions

### Subscribe to POI Changes
```javascript
const subscription = supabase
  .channel('pois_changes')
  .on(
    'postgres_changes',
    {
      event: '*',
      schema: 'public',
      table: 'pois'
    },
    (payload) => {
      console.log('Change received!', payload)
    }
  )
  .subscribe()
```

## Error Responses

### 400 Bad Request
```json
{
  "code": "PGRST102",
  "message": "Invalid request parameters",
  "details": "latitude must be between 24.0 and 25.0"
}
```

### 401 Unauthorized
```json
{
  "code": "PGRST301",
  "message": "JWT expired",
  "hint": "Please sign in again"
}
```

### 403 Forbidden
```json
{
  "code": "42501",
  "message": "Row level security violation",
  "details": "User does not have permission to access this resource"
}
```

### 409 Conflict
```json
{
  "code": "23505",
  "message": "Duplicate key violation",
  "details": "POI with this address code already exists"
}
```

## Rate Limits

Supabase enforces the following rate limits:
- **Free Tier**: 500 requests per hour per API key
- **Pro Tier**: 10,000 requests per hour per API key
- **Real-time**: 100 concurrent connections

## Best Practices

1. **Use Select Filters**: Only fetch the columns you need
2. **Pagination**: Use `limit` and `offset` for large datasets
3. **Caching**: Cache category data as it rarely changes
4. **Batch Operations**: Use bulk inserts when possible
5. **Real-time**: Unsubscribe when components unmount
6. **Error Handling**: Always handle network and permission errors

## Code Examples

### TypeScript Client
```typescript
import { supabase } from './lib/supabase';

// Fetch POIs with related data
const { data: pois, error } = await supabase
  .from('pois')
  .select(`
    *,
    category:poi_categories(*),
    surveyor:user_profiles(full_name, role)
  `)
  .eq('status', 'verified')
  .order('created_at', { ascending: false })
  .limit(50);

// Create new POI
const { data, error } = await supabase
  .from('pois')
  .insert({
    category_id: categoryId,
    name: 'New Location',
    latitude: 24.7136,
    longitude: 46.6753,
    surveyor_id: user.id,
    status: 'draft',
  });

// Proximity search
const { data: nearby } = await supabase.rpc('find_nearby_pois', {
  lat: 24.7136,
  lng: 46.6753,
  radius: 5000,
});
```

---

For additional support, refer to the [Supabase Documentation](https://supabase.com/docs).
