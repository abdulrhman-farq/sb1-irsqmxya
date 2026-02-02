import { useEffect, useState } from 'react';
import { supabase } from '../lib/supabase';
import { POI, POICategory } from '../types/database.types';
import { MapView } from '../components/map/MapView';
import { Navbar } from '../components/layout/Navbar';
import { useAuth } from '../contexts/AuthContext';
import {
  MapPin,
  TrendingUp,
  AlertCircle,
  CheckCircle,
  Filter,
  Search,
} from 'lucide-react';
import { getConfidenceLabel, getDaysSinceConfirmed } from '../lib/spatial';

export function DashboardPage() {
  const { profile } = useAuth();
  const [pois, setPois] = useState<POI[]>([]);
  const [categories, setCategories] = useState<POICategory[]>([]);
  const [selectedPOI, setSelectedPOI] = useState<POI | null>(null);
  const [filterCategory, setFilterCategory] = useState<string>('');
  const [searchQuery, setSearchQuery] = useState('');
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState({
    total: 0,
    fresh: 0,
    stale: 0,
    avgConfidence: 0,
  });

  useEffect(() => {
    loadData();
    setupRealtimeSubscription();
  }, []);

  const loadData = async () => {
    setLoading(true);
    try {
      const [poisResult, categoriesResult, statsResult] = await Promise.all([
        supabase
          .from('pois')
          .select('*, category:poi_categories(*), surveyor:user_profiles(*)')
          .order('created_at', { ascending: false }),
        supabase.from('poi_categories').select('*').order('name'),
        supabase.rpc('get_poi_statistics') as any,
      ]);

      if (poisResult.data) setPois(poisResult.data as any);
      if (categoriesResult.data) setCategories(categoriesResult.data);

      if (statsResult.data) {
        const totalStats = (statsResult.data as any[]).reduce(
          (acc: any, row: any) => ({
            total: acc.total + (row.total_count || 0),
            fresh: acc.fresh + (row.fresh_count || 0),
            stale: acc.stale + (row.stale_count || 0),
            avgConfidence: acc.avgConfidence + (row.avg_confidence || 0),
          }),
          { total: 0, fresh: 0, stale: 0, avgConfidence: 0 }
        );

        setStats({
          ...totalStats,
          avgConfidence: totalStats.avgConfidence / ((statsResult.data as any[]).length || 1),
        });
      }
    } catch (error) {
      console.error('Error loading data:', error);
    } finally {
      setLoading(false);
    }
  };

  const setupRealtimeSubscription = () => {
    const subscription = supabase
      .channel('pois_changes')
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'pois' },
        () => {
          loadData();
        }
      )
      .subscribe();

    return () => {
      subscription.unsubscribe();
    };
  };

  const filteredPOIs = pois.filter((poi) => {
    const matchesCategory = !filterCategory || poi.category_id === filterCategory;
    const matchesSearch =
      !searchQuery ||
      poi.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
      poi.name_ar?.includes(searchQuery);
    return matchesCategory && matchesSearch;
  });

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center">
        <div className="text-center">
          <div className="inline-block animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
          <p className="mt-4 text-gray-600">Loading dashboard...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      <Navbar />

      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div className="mb-8">
          <h1 className="text-3xl font-bold text-gray-900 mb-2">
            {profile?.role === 'surveyor' ? 'Field Survey' : 'Audit'} Dashboard
          </h1>
          <p className="text-gray-600">
            Overview of geospatial data across Riyadh
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
          <div className="bg-white rounded-xl shadow-sm p-6 border border-gray-200">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm text-gray-600 mb-1">Total POIs</p>
                <p className="text-3xl font-bold text-gray-900">{stats.total}</p>
              </div>
              <MapPin className="w-12 h-12 text-blue-600" />
            </div>
          </div>

          <div className="bg-white rounded-xl shadow-sm p-6 border border-gray-200">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm text-gray-600 mb-1">Fresh Data</p>
                <p className="text-3xl font-bold text-green-600">{stats.fresh}</p>
              </div>
              <CheckCircle className="w-12 h-12 text-green-600" />
            </div>
          </div>

          <div className="bg-white rounded-xl shadow-sm p-6 border border-gray-200">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm text-gray-600 mb-1">Needs Update</p>
                <p className="text-3xl font-bold text-orange-600">{stats.stale}</p>
              </div>
              <AlertCircle className="w-12 h-12 text-orange-600" />
            </div>
          </div>

          <div className="bg-white rounded-xl shadow-sm p-6 border border-gray-200">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm text-gray-600 mb-1">Avg Confidence</p>
                <p className="text-3xl font-bold text-blue-600">
                  {Math.round(stats.avgConfidence)}%
                </p>
              </div>
              <TrendingUp className="w-12 h-12 text-blue-600" />
            </div>
          </div>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div className="lg:col-span-2">
            <div className="bg-white rounded-xl shadow-sm border border-gray-200 overflow-hidden">
              <div className="h-[600px]">
                <MapView pois={filteredPOIs} onPOIClick={setSelectedPOI} />
              </div>
            </div>
          </div>

          <div className="space-y-6">
            <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
              <h3 className="text-lg font-semibold text-gray-900 mb-4 flex items-center">
                <Filter className="w-5 h-5 mr-2" />
                Filters
              </h3>

              <div className="space-y-4">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-2">
                    <Search className="w-4 h-4 inline mr-1" />
                    Search
                  </label>
                  <input
                    type="text"
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    placeholder="Search by name..."
                    className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500"
                  />
                </div>

                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-2">
                    Category
                  </label>
                  <select
                    value={filterCategory}
                    onChange={(e) => setFilterCategory(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500"
                  >
                    <option value="">All Categories</option>
                    {categories.map((cat) => (
                      <option key={cat.id} value={cat.id}>
                        {cat.name} ({cat.name_ar})
                      </option>
                    ))}
                  </select>
                </div>

                <button
                  onClick={() => {
                    setFilterCategory('');
                    setSearchQuery('');
                  }}
                  className="w-full px-4 py-2 text-sm text-gray-700 bg-gray-100 hover:bg-gray-200 rounded-lg transition-colors"
                >
                  Clear Filters
                </button>
              </div>
            </div>

            {selectedPOI && (
              <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
                <h3 className="text-lg font-semibold text-gray-900 mb-4">
                  Selected POI
                </h3>

                <div className="space-y-3">
                  <div>
                    <p className="text-sm text-gray-600">Name</p>
                    <p className="font-medium">{selectedPOI.name}</p>
                    {selectedPOI.name_ar && (
                      <p className="text-sm text-gray-500">{selectedPOI.name_ar}</p>
                    )}
                  </div>

                  <div>
                    <p className="text-sm text-gray-600">Status</p>
                    <span className="inline-block px-2 py-1 text-xs font-medium bg-blue-100 text-blue-800 rounded">
                      {selectedPOI.status}
                    </span>
                  </div>

                  <div>
                    <p className="text-sm text-gray-600">Confidence</p>
                    <p className="font-medium">
                      {selectedPOI.confidence_score}% -{' '}
                      {getConfidenceLabel(selectedPOI.confidence_score)}
                    </p>
                    <p className="text-xs text-gray-500">
                      Last confirmed {getDaysSinceConfirmed(selectedPOI.last_confirmed_at)} days ago
                    </p>
                  </div>

                  {selectedPOI.short_address_code && (
                    <div>
                      <p className="text-sm text-gray-600">Address Code</p>
                      <p className="font-mono text-sm">{selectedPOI.short_address_code}</p>
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
