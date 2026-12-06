import { Link } from 'react-router-dom';
import { AccountCard } from '../components/AccountCard';
import { ErrorBanner } from '../components/ErrorBanner';
import { Spinner } from '../components/Spinner';
import { useAccounts } from '../hooks/useAccounts';
import { t } from '../i18n';

export default function Dashboard() {
  const { data, isLoading, error } = useAccounts();
  return (
    <section>
      <h1>{t('dashboard.title')}</h1>
      <ErrorBanner error={error} />
      {isLoading && <Spinner />}
      {data?.length === 0 && <p>{t('dashboard.empty')}</p>}
      <div className="account-grid">
        {data?.filter((a) => a.status !== 'CLOSED').map((a) => <AccountCard key={a.accountId} account={a} />)}
      </div>
      <Link to="/open-account" className="button">{t('dashboard.open')}</Link>
    </section>
  );
}
