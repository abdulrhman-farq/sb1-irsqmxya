# Deployment Guide

## Production Deployment Checklist

### Pre-Deployment

- [x] Database schema deployed with PostGIS
- [x] Row-Level Security policies configured
- [x] Audit logging triggers active
- [x] Spatial indexes created
- [x] Default POI categories seeded
- [x] Environment variables configured

### Environment Variables

The following environment variables are configured in `.env`:

```env
VITE_SUPABASE_URL=https://caqitzukqtcdhebzjhil.supabase.co
VITE_SUPABASE_ANON_KEY=<your-anon-key>
VITE_MAPBOX_TOKEN=<your-mapbox-token>
```

### Database Migrations

Two migrations have been applied:

1. **001_initial_schema_with_postgis**
   - Creates user_profiles, poi_categories, pois, and audit_log tables
   - Enables PostGIS extension
   - Sets up spatial indexes
   - Configures RLS policies
   - Creates audit triggers
   - Seeds default categories

2. **002_spatial_functions**
   - Adds find_nearby_pois function for proximity searches
   - Adds update_poi_confidence_scores function
   - Adds get_stale_pois function
   - Adds get_poi_statistics function

### Build & Deploy

```bash
# Install dependencies
npm install

# Type check
npm run typecheck

# Build for production
npm run build

# Preview production build
npm run preview
```

### Deployment Platforms

#### Vercel (Recommended)
```bash
vercel deploy --prod
```

#### Netlify
```bash
netlify deploy --prod
```

#### Static Hosting
Deploy the `dist` folder to any static hosting service (AWS S3, Azure Blob Storage, etc.)

### Post-Deployment Verification

1. **Authentication**: Test login and registration
2. **Map Loading**: Verify Mapbox renders correctly
3. **POI Creation**: Test surveyor workflow
4. **Real-time Updates**: Verify live synchronization
5. **Audit Trail**: Check auditor access
6. **Geofencing**: Test boundary validation
7. **Mobile Responsive**: Test on various devices

### Performance Monitoring

Monitor these metrics:
- Map load time: < 2 seconds
- POI query time: < 500ms
- Real-time latency: < 1 second
- Database connections: < 100 concurrent

### Security Checklist

- [x] HTTPS enabled
- [x] RLS policies active
- [x] Input validation in place
- [x] SQL injection prevention
- [x] XSS protection
- [x] CORS configured
- [x] Rate limiting (Supabase)

### Backup & Recovery

Supabase provides:
- Daily automated backups
- Point-in-time recovery
- 7-day retention (configurable)

### Scaling Considerations

**Current Configuration**:
- Supabase Free/Pro tier
- Single region deployment
- Auto-scaling enabled

**Future Scaling**:
- Multi-region deployment
- CDN for static assets
- Database read replicas
- Connection pooling optimization

### Monitoring & Alerts

Set up alerts for:
- Database connection pool exhaustion
- API error rates > 1%
- Response times > 3 seconds
- Failed authentication attempts > 10/minute

### Maintenance

**Weekly**:
- Review audit logs
- Check data quality metrics
- Update stale POI confidence scores

**Monthly**:
- Database performance tuning
- Security audit
- Dependency updates

**Quarterly**:
- User feedback review
- Feature prioritization
- Capacity planning

### Rollback Procedure

If issues occur:
1. Revert to previous deployment
2. Restore database from backup if needed
3. Notify users of downtime
4. Investigate root cause
5. Deploy hotfix

### Contact Information

**System Administrator**: [Your Contact]
**Database Admin**: Supabase Support
**Hosting Provider**: [Your Provider]

---

Last Updated: 2026-02-02
