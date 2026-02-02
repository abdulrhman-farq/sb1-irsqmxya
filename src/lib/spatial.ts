import { supabase } from './supabase';
import { ProximitySearchParams, ProximityResult } from '../types/database.types';

export const RIYADH_BOUNDS = {
  minLat: 24.0,
  maxLat: 25.0,
  minLng: 46.0,
  maxLng: 47.0,
};

export function isWithinRiyadhBounds(lat: number, lng: number): boolean {
  return (
    lat >= RIYADH_BOUNDS.minLat &&
    lat <= RIYADH_BOUNDS.maxLat &&
    lng >= RIYADH_BOUNDS.minLng &&
    lng <= RIYADH_BOUNDS.maxLng
  );
}

export function validateShortAddressCode(code: string): boolean {
  const pattern = /^[A-Z]{4}[0-9]{4}$/;
  return pattern.test(code);
}

export async function findNearbyPOIs(
  params: ProximitySearchParams
): Promise<ProximityResult[]> {
  const { latitude, longitude, radius_meters } = params;

  if (!isWithinRiyadhBounds(latitude, longitude)) {
    throw new Error('Coordinates are outside Riyadh bounds');
  }

  const { data, error } = await supabase.rpc('find_nearby_pois', {
    lat: latitude,
    lng: longitude,
    radius: radius_meters,
  } as any);

  if (error) {
    throw error;
  }

  return data as ProximityResult[];
}

export function calculateDistance(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number
): number {
  const R = 6371e3;
  const φ1 = (lat1 * Math.PI) / 180;
  const φ2 = (lat2 * Math.PI) / 180;
  const Δφ = ((lat2 - lat1) * Math.PI) / 180;
  const Δλ = ((lon2 - lon1) * Math.PI) / 180;

  const a =
    Math.sin(Δφ / 2) * Math.sin(Δφ / 2) +
    Math.cos(φ1) * Math.cos(φ2) * Math.sin(Δλ / 2) * Math.sin(Δλ / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));

  return R * c;
}

export function getConfidenceLabel(score: number): string {
  if (score >= 100) return 'Excellent';
  if (score >= 75) return 'Good';
  if (score >= 50) return 'Fair';
  return 'Needs Update';
}

export function getConfidenceColor(score: number): string {
  if (score >= 100) return '#10b981';
  if (score >= 75) return '#3b82f6';
  if (score >= 50) return '#f59e0b';
  return '#ef4444';
}

export function getDaysSinceConfirmed(lastConfirmedAt: string): number {
  const now = new Date();
  const confirmed = new Date(lastConfirmedAt);
  const diff = now.getTime() - confirmed.getTime();
  return Math.floor(diff / (1000 * 60 * 60 * 24));
}

export function formatCoordinates(lat: number, lng: number): string {
  const latDir = lat >= 0 ? 'N' : 'S';
  const lngDir = lng >= 0 ? 'E' : 'W';
  return `${Math.abs(lat).toFixed(6)}°${latDir}, ${Math.abs(lng).toFixed(6)}°${lngDir}`;
}
