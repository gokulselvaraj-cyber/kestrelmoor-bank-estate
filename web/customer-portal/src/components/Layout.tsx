import { ReactNode, useEffect } from 'react';
import { setTokenProvider } from '../api/client';
import { useAuth } from '../auth/useAuth';
import { NavBar } from './NavBar';

export function Layout({ children }: { children: ReactNode }) {
  const auth = useAuth();
  useEffect(() => setTokenProvider(() => auth.accessToken), [auth.accessToken]);
  return (
    <div className="layout">
      <NavBar />
      <main className="content">{children}</main>
      <footer className="footer">
        Kestrelmoor Bank plc. Authorised by the Prudential Regulation Authority.
      </footer>
    </div>
  );
}
