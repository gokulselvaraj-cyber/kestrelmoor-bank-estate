import { Link, useParams } from 'react-router-dom';
import { BalanceBadge } from '../components/BalanceBadge';
import { PaymentHistory } from '../components/PaymentHistory';
import { Spinner } from '../components/Spinner';
import { useAccount } from '../hooks/useAccounts';
import { productName, sortCode } from '../utils/format';

export default function AccountDetail() {
  const { accountId = '' } = useParams();
  const { data, isLoading } = useAccount(accountId);
  if (isLoading || !data) {
    return <Spinner />;
  }
  return (
    <section>
      <h1>{productName(data.productCode)}</h1>
      <p className="muted">
        Sort code {sortCode(data.sortCode)}, account {data.accountNumber}
      </p>
      <BalanceBadge accountId={accountId} />
      <nav className="sub-nav">
        <Link to="/payments/new" state={{ from: accountId }}>Make a payment</Link>
        <Link to={`/accounts/${accountId}/statements`}>Statements</Link>
        <Link to={`/accounts/${accountId}/standing-orders`}>Standing orders</Link>
      </nav>
      <h2>Recent payments</h2>
      <PaymentHistory accountId={accountId} />
    </section>
  );
}
