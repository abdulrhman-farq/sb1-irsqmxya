import { useState } from 'react';
import { Navigate } from 'react-router-dom';
import { useAuth } from '../contexts/AuthContext';
import { LoginForm } from '../components/auth/LoginForm';
import { RegisterForm } from '../components/auth/RegisterForm';
import { Map } from 'lucide-react';

export function AuthPage() {
  const { user } = useAuth();
  const [isLogin, setIsLogin] = useState(true);

  if (user) {
    return <Navigate to="/dashboard" replace />;
  }

  return (
    <div className="min-h-screen bg-gradient-to-br from-blue-50 via-white to-green-50 flex items-center justify-center p-4">
      <div className="absolute top-8 left-8 flex items-center space-x-2">
        <Map className="w-10 h-10 text-blue-600" />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Riyadh Geodirectory</h1>
          <p className="text-sm text-gray-600">Geospatial Surveying & Auditing System</p>
        </div>
      </div>

      {isLogin ? (
        <LoginForm onToggleMode={() => setIsLogin(false)} />
      ) : (
        <RegisterForm onToggleMode={() => setIsLogin(true)} />
      )}
    </div>
  );
}
