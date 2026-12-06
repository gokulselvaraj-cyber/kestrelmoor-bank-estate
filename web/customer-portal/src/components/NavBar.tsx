import { NavLink } from 'react-router-dom';
import { useAuth } from '../auth/useAuth';
import { t } from '../i18n';

export function NavBar() {
  const { displayName, signOut } = useAuth();
  return (
    <nav className="navbar">
      <span className="brand">Kestrelmoor</span>
      <NavLink to="/">{t('dashboard.title')}</NavLink>
      <NavLink to="/payments/new">{t('payment.title')}</NavLink>
      <NavLink to="/profile">{t('profile.title')}</NavLink>
      <NavLink to="/payees">Payees</NavLink>
      <NavLink to="/settings">Settings</NavLink>
      <NavLink to="/help">Help</NavLink>
      <span className="spacer" />
      {displayName && <span className="hello">Hello, {displayName}</span>}
      <button type="button" onClick={() => signOut()}>{t('common.signout')}</button>
    </nav>
  );
}
