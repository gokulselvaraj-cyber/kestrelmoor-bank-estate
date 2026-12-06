import { Link } from 'react-router-dom';
import { Account } from '../api/types';
import { maskAccountNumber, productName, sortCode } from '../utils/format';
import { BalanceBadge } from './BalanceBadge';

export function AccountCard({ account }: { account: Account }) {
  return (
    <Link to={`/accounts/${account.accountId}`} className="account-card">
      <h3>{productName(account.productCode)}</h3>
      <p className="muted">
        {sortCode(account.sortCode)} {maskAccountNumber(account.accountNumber)}
      </p>
      <BalanceBadge accountId={account.accountId} />
    </Link>
  );
}
