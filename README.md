# Riyadh Geospatial Directory 2026

A comprehensive geospatial surveying and auditing system for Riyadh, Saudi Arabia. This production-ready application enables field surveyors to collect Points of Interest (POI) data with GPS coordinates and allows auditors to track and verify changes over time.

## Features

### Core Functionality

- **User Authentication**: JWT-based authentication with role-based access control (Surveyors and Auditors)
- **Interactive Map Interface**: Powered by Mapbox GL with real-time POI visualization
- **Geospatial Data Collection**: Field surveyors can capture POI data with GPS coordinates
- **Dynamic Forms**: XLSForm-based category-specific field rendering
- **Audit Trail**: Complete temporal tracking of all data changes
- **Real-time Updates**: Live synchronization of POI updates across all users
- **Data Freshness Tracking**: 90-day confidence scoring system
- **Geofencing**: Riyadh boundary validation (24.0-25.0 Lat, 46.0-47.0 Lng)
- **National Address Support**: Validation for Saudi Arabia's National Address System

### Technical Features

- **PostGIS Integration**: Advanced spatial queries and proximity searches
- **Row-Level Security**: Comprehensive RLS policies for data protection
- **Automatic Audit Logging**: Database triggers for change tracking
- **Responsive Design**: Mobile-first design that works on all devices
- **TypeScript**: Full type safety across the application
- **Modern UI**: Clean, professional interface built with Tailwind CSS

## Technology Stack

### Frontend
- **React 18** with TypeScript
- **Vite** for blazing-fast development
- **React Router** for client-side routing
- **Tailwind CSS** for styling
- **Mapbox GL** for interactive maps
- **Lucide React** for icons

### Backend
- **Supabase** (PostgreSQL with PostGIS)
- **Row-Level Security** for authorization
- **Database Functions** for complex spatial queries
- **Real-time Subscriptions** for live updates

### Database
- **PostgreSQL 15+** with PostGIS extension
- **Spatial Indexing** (GIST) for performance
- **Automatic Triggers** for audit logging
- **Multi-AZ Deployment** ready

## Project Structure

```
project/
├── src/
│   ├── components/
│   │   ├── auth/              # Authentication components
│   │   │   ├── LoginForm.tsx
│   │   │   ├── RegisterForm.tsx
│   │   │   └── ProtectedRoute.tsx
│   │   ├── layout/            # Layout components
│   │   │   └── Navbar.tsx
│   │   └── map/               # Map components
│   │       └── MapView.tsx
│   ├── contexts/              # React contexts
│   │   └── AuthContext.tsx
│   ├── lib/                   # Core utilities
│   │   ├── supabase.ts       # Supabase client
│   │   └── spatial.ts        # Spatial utilities
│   ├── pages/                 # Page components
│   │   ├── AuthPage.tsx      # Login/Register
│   │   ├── DashboardPage.tsx # Main dashboard
│   │   ├── SurveyPage.tsx    # Survey form
│   │   └── AuditPage.tsx     # Audit logs
│   ├── types/                 # TypeScript types
│   │   └── database.types.ts
│   ├── App.tsx
│   ├── main.tsx
│   └── index.css
├── .env                       # Environment variables
├── package.json
├── tsconfig.json
├── vite.config.ts
└── tailwind.config.js
```

## Database Schema

### Tables

1. **user_profiles**: Extended user information with roles
2. **poi_categories**: POI categories with XLSForm schemas
3. **pois**: Points of Interest with spatial data
4. **audit_log**: Complete change history

### Key Features

- **Spatial Columns**: PostGIS geography type with SRID 4326
- **Spatial Indexes**: GIST indexes for fast proximity queries
- **Constraints**: Geofence validation and address code format validation
- **Triggers**: Automatic audit logging and timestamp updates
- **Functions**: Proximity search, confidence scoring, statistics

## Getting Started

### Prerequisites

- Node.js 18+ and npm
- Supabase account (database already configured)

### Installation

1. Clone the repository
2. Install dependencies:
   ```bash
   npm install
   ```

3. Environment variables are already configured in `.env`

### Development

Start the development server:
```bash
npm run dev
```

The application will be available at `http://localhost:5173`

### Building for Production

```bash
npm run build
```

The built files will be in the `dist` directory.

### Type Checking

```bash
npm run typecheck
```

## User Roles

### Surveyor
- Create new POI entries
- Update own POI entries
- View all POIs on the map
- Access GPS location services
- Submit category-specific data

### Auditor
- View all POIs and data
- Access complete audit trail
- View temporal data comparisons
- Update and verify any POI
- Generate data quality reports

## Default POI Categories

The system comes pre-configured with these categories:

1. **Mosque** (مسجد)
   - Prayer capacity, parking, ablution facilities, women's section

2. **Restaurant** (مطعم)
   - Cuisine type, price range, seating capacity, delivery

3. **Hospital** (مستشفى)
   - Hospital type, emergency services, bed capacity, specializations

4. **School** (مدرسة)
   - Education level, student capacity, gender, facilities

5. **Shopping Mall** (مول تجاري)
   - Number of stores, cinema, food court, parking

6. **Gas Station** (محطة وقود)
   - Fuel types, convenience store, car wash, 24-hour service

## Data Quality

### 90-Day Freshness Rule

POIs are automatically scored based on last confirmation:
- **0-30 days**: 100% (Excellent)
- **31-60 days**: 75% (Good)
- **61-90 days**: 50% (Fair)
- **90+ days**: 25% (Needs Update)

### Validation Rules

- **GPS Coordinates**: Must be within Riyadh bounds
- **Address Code**: Format must be AAAA9999 (4 letters + 4 numbers)
- **Required Fields**: Category, name, and coordinates
- **Automatic Timestamps**: Created and updated timestamps

## Security Features

### Authentication
- Email/password authentication via Supabase
- Secure password hashing
- Session management with automatic refresh
- Role-based access control

### Authorization
- Row-Level Security (RLS) on all tables
- Surveyors can only modify their own POIs
- Auditors have read-only access to audit logs
- Protected API endpoints

### Data Protection
- HTTPS/TLS encryption in transit
- AES-256 encryption at rest
- Input validation and sanitization
- SQL injection prevention

## Real-time Features

The application uses Supabase real-time subscriptions to provide:
- Live POI updates on the map
- Instant notification of changes
- Collaborative data collection
- Automatic UI synchronization

## Spatial Queries

### Proximity Search
Find POIs within a specified radius using PostGIS:
```sql
SELECT * FROM find_nearby_pois(lat, lng, radius_meters)
```

### Distance Calculation
Haversine formula for accurate distance measurements between coordinates.

### Geofencing
Automatic validation ensures all POIs are within Riyadh boundaries.

## API Endpoints

All data access is through Supabase's auto-generated REST API:
- `GET /pois` - List all POIs
- `POST /pois` - Create new POI
- `PATCH /pois/:id` - Update POI
- `DELETE /pois/:id` - Delete POI
- `GET /audit_log` - View audit trail
- `RPC /find_nearby_pois` - Proximity search
- `RPC /get_poi_statistics` - Statistics

## Performance Optimizations

- Spatial indexes (GIST) for fast queries
- Vector tiles for map rendering
- Lazy loading of components
- Debounced search inputs
- Optimized bundle size with code splitting
- CDN delivery for static assets

## Browser Support

- Chrome/Edge (latest 2 versions)
- Firefox (latest 2 versions)
- Safari (latest 2 versions)
- Mobile Safari (iOS 14+)
- Chrome Mobile (Android 10+)

## Future Enhancements

- Photo upload for POI verification
- Offline mode with service workers
- Bulk import/export functionality
- Advanced reporting and analytics
- Mobile native apps
- Multi-language support
- Machine learning for data validation

## Contributing

This is a production system for the Riyadh Geospatial Directory. All changes must be reviewed and approved by the system administrator.

## License

Proprietary - All rights reserved

## Support

For technical support or questions, contact the system administrator.

---

Built with modern web technologies for the future of geospatial data management in Riyadh.
