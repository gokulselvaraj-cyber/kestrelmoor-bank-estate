import { useLocation } from 'react-router-dom';
import { Spinner } from '../components/Spinner';
import { PaymentWizard } from '../features/payments/PaymentWizard';
import { useAccounts } from '../hooks/useAccounts';

export default function Payments() {
  const { data, isLoading } = useAccounts();
  const location = useLocation();
  if (isLoading || !data) {
    return <Spinner />;
  }
  const wanted = (location.state as { from?: string } | null)?.from;
  const payable = data.filter((a) => a.status === 'ACTIVE' && ['CUR', 'CPL', 'STU', 'BUS'].includes(a.productCode));
  const from = payable.find((a) => a.accountId === wanted) ?? payable[0];
  if (!from) {
    return <p>You need a current account to make payments.</p>;
  }
  return <PaymentWizard from={from} />;
}
