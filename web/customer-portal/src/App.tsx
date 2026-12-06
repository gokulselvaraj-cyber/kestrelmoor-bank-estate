import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './auth/useAuth';
import { Layout } from './components/Layout';
import AccountDetail from './pages/AccountDetail';
import Dashboard from './pages/Dashboard';
import Login from './pages/Login';
import NotFound from './pages/NotFound';
import OpenAccount from './pages/OpenAccount';
import Payments from './pages/Payments';
import Profile from './pages/Profile';
import Help from './pages/Help';
import Payees from './pages/Payees';
import Settings from './pages/Settings';
import StandingOrders from './pages/StandingOrders';
import Statements from './pages/Statements';

export default function App() {
  const { signedIn } = useAuth();
  if (!signedIn) {
    return (
      <Routes>
        <Route path="*" element={<Login />} />
      </Routes>
    );
  }
  return (
    <Layout>
      <Routes>
        <Route path="/" element={<Dashboard />} />
        <Route path="/accounts/:accountId" element={<AccountDetail />} />
        <Route path="/accounts/:accountId/statements" element={<Statements />} />
        <Route path="/accounts/:accountId/standing-orders" element={<StandingOrders />} />
        <Route path="/payees" element={<Payees />} />
        <Route path="/settings" element={<Settings />} />
        <Route path="/help" element={<Help />} />
        <Route path="/open-account" element={<OpenAccount />} />
        <Route path="/payments/new" element={<Payments />} />
        <Route path="/profile" element={<Profile />} />
        <Route path="/login" element={<Navigate to="/" replace />} />
        <Route path="*" element={<NotFound />} />
      </Routes>
    </Layout>
  );
}
