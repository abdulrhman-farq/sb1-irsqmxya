import { useEffect, useRef, useState } from 'react';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { MAPBOX_TOKEN, RIYADH_CENTER, RIYADH_BOUNDS } from '../../lib/supabase';
import { POI } from '../../types/database.types';
import { getConfidenceColor } from '../../lib/spatial';

mapboxgl.accessToken = MAPBOX_TOKEN;

interface MapViewProps {
  pois: POI[];
  onPOIClick?: (poi: POI) => void;
  center?: [number, number];
  zoom?: number;
  showControls?: boolean;
}

export function MapView({
  pois,
  onPOIClick,
  center = RIYADH_CENTER,
  zoom = 11,
  showControls = true,
}: MapViewProps) {
  const mapContainer = useRef<HTMLDivElement>(null);
  const map = useRef<mapboxgl.Map | null>(null);
  const markers = useRef<mapboxgl.Marker[]>([]);
  const [mapLoaded, setMapLoaded] = useState(false);

  useEffect(() => {
    if (!mapContainer.current || map.current) return;

    map.current = new mapboxgl.Map({
      container: mapContainer.current,
      style: 'mapbox://styles/mapbox/streets-v12',
      center: center,
      zoom: zoom,
      maxBounds: RIYADH_BOUNDS,
    });

    if (showControls) {
      map.current.addControl(new mapboxgl.NavigationControl(), 'top-right');
      map.current.addControl(
        new mapboxgl.GeolocateControl({
          positionOptions: {
            enableHighAccuracy: true,
          },
          trackUserLocation: true,
          showUserHeading: true,
        }),
        'top-right'
      );
    }

    map.current.on('load', () => {
      setMapLoaded(true);
    });

    return () => {
      markers.current.forEach((marker) => marker.remove());
      map.current?.remove();
      map.current = null;
    };
  }, []);

  useEffect(() => {
    if (!map.current || !mapLoaded) return;

    markers.current.forEach((marker) => marker.remove());
    markers.current = [];

    pois.forEach((poi) => {
      const el = document.createElement('div');
      el.className = 'custom-marker';
      el.style.width = '32px';
      el.style.height = '32px';
      el.style.borderRadius = '50%';
      el.style.backgroundColor = getConfidenceColor(poi.confidence_score);
      el.style.border = '3px solid white';
      el.style.boxShadow = '0 2px 4px rgba(0,0,0,0.3)';
      el.style.cursor = 'pointer';
      el.style.display = 'flex';
      el.style.alignItems = 'center';
      el.style.justifyContent = 'center';

      const icon = document.createElement('span');
      icon.style.color = 'white';
      icon.style.fontSize = '16px';
      icon.style.fontWeight = 'bold';
      icon.textContent = poi.name.charAt(0);
      el.appendChild(icon);

      const marker = new mapboxgl.Marker(el)
        .setLngLat([poi.longitude, poi.latitude])
        .setPopup(
          new mapboxgl.Popup({ offset: 25 }).setHTML(`
            <div class="p-2">
              <h3 class="font-bold text-sm mb-1">${poi.name}</h3>
              ${poi.name_ar ? `<p class="text-xs text-gray-600 mb-2">${poi.name_ar}</p>` : ''}
              <p class="text-xs text-gray-500">Status: ${poi.status}</p>
              <p class="text-xs text-gray-500">Confidence: ${poi.confidence_score}%</p>
            </div>
          `)
        )
        .addTo(map.current!);

      el.addEventListener('click', () => {
        if (onPOIClick) {
          onPOIClick(poi);
        }
      });

      markers.current.push(marker);
    });
  }, [pois, mapLoaded, onPOIClick]);

  return (
    <div className="relative w-full h-full">
      <div ref={mapContainer} className="absolute inset-0" />
      {!mapLoaded && (
        <div className="absolute inset-0 flex items-center justify-center bg-gray-100">
          <div className="text-center">
            <div className="inline-block animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
            <p className="mt-4 text-gray-600">Loading map...</p>
          </div>
        </div>
      )}
    </div>
  );
}
