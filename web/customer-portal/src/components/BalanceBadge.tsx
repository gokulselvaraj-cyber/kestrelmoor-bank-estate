import { useBalance } from '../hooks/useAccounts';
import { t } from '../i18n';
import { money } from '../utils/format';
import { Spinner } from './Spinner';

export function BalanceBadge({ accountId }: { accountId: string }) {
  const { data, isLoading, isError } = useBalance(accountId);
  if (isLoading) {
    return <Spinner small />;
  }
  if (isError || !data) {
    return <span className="muted">Balance unavailable</span>;
  }
  return (
    <div className="balance">
      <strong>{money(data.availableBalance, data.currency)}</strong>
      <span className="muted"> {t('balance.available')}</span>
      {data.heldAmount > 0 && (
        <div className="muted small">
          {t('balance.held')}: {money(data.heldAmount, data.currency)}
        </div>
      )}
    </div>
  );
}
