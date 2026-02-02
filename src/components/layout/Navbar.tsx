import { Link } from 'react-router-dom';
import { useAuth } from '../../contexts/AuthContext';
import { Map, LogOut, User, BarChart3, FileText } from 'lucide-react';

export function Navbar() {
  const { user, profile, signOut } = useAuth();

  if (!user) return null;

  return (
    <nav className="bg-white border-b border-gray-200 sticky top-0 z-50">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="flex justify-between items-center h-16">
          <div className="flex items-center space-x-8">
            <Link to="/" className="flex items-center space-x-2">
              <Map className="w-8 h-8 text-blue-600" />
              <span className="text-xl font-bold text-gray-900">
                Riyadh Geodirectory
              </span>
            </Link>

            <div className="hidden md:flex space-x-4">
              <Link
                to="/dashboard"
                className="flex items-center space-x-2 px-3 py-2 rounded-lg text-gray-700 hover:bg-gray-100 transition-colors"
              >
                <BarChart3 className="w-4 h-4" />
                <span>Dashboard</span>
              </Link>

              {profile?.role === 'surveyor' && (
                <Link
                  to="/survey"
                  className="flex items-center space-x-2 px-3 py-2 rounded-lg text-gray-700 hover:bg-gray-100 transition-colors"
                >
                  <FileText className="w-4 h-4" />
                  <span>New Survey</span>
                </Link>
              )}

              {profile?.role === 'auditor' && (
                <Link
                  to="/audit"
                  className="flex items-center space-x-2 px-3 py-2 rounded-lg text-gray-700 hover:bg-gray-100 transition-colors"
                >
                  <FileText className="w-4 h-4" />
                  <span>Audit Logs</span>
                </Link>
              )}
            </div>
          </div>

          <div className="flex items-center space-x-4">
            <div className="flex items-center space-x-2 px-3 py-2 bg-gray-50 rounded-lg">
              <User className="w-4 h-4 text-gray-600" />
              <div className="text-sm">
                <p className="font-medium text-gray-900">{profile?.full_name}</p>
                <p className="text-xs text-gray-500 capitalize">{profile?.role}</p>
              </div>
            </div>

            <button
              onClick={() => signOut()}
              className="flex items-center space-x-2 px-4 py-2 text-red-600 hover:bg-red-50 rounded-lg transition-colors"
            >
              <LogOut className="w-4 h-4" />
              <span className="text-sm font-medium">Sign Out</span>
            </button>
          </div>
        </div>
      </div>
    </nav>
  );
}
