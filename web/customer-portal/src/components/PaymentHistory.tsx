import { usePayments } from '../hooks/usePayments';
import { money, shortDate } from '../utils/format';
import { Spinner } from './Spinner';

const STATUS_LABEL: Record<string, string> = {
  SETTLED: 'Sent',
  PENDING: 'Sending',
  REVIEW: 'Being checked',
  REJECTED: 'Not sent',
  FAILED: 'Failed',
  RECEIVED: 'Received',
};

export function PaymentHistory({ accountId }: { accountId: string }) {
  const { data, isLoading } = usePayments(accountId);
  if (isLoading) {
    return <Spinner />;
  }
  if (!data?.length) {
    return <p className="muted">No payments yet.</p>;
  }
  return (
    <table className="payments">
      <thead>
        <tr>
          <th>Date</th>
          <th>Reference</th>
          <th>Status</th>
          <th className="num">Amount</th>
        </tr>
      </thead>
      <tbody>
        {data.map((p) => (
          <tr key={p.paymentId}>
            <td>{shortDate(p.createdAt)}</td>
            <td>{p.reference}</td>
            <td>{STATUS_LABEL[p.status] ?? p.status}</td>
            <td className="num">-{money(p.amount, p.currency)}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
