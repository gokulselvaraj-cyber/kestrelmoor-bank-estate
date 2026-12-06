import { FormEvent, useState } from 'react';
import { useParams } from 'react-router-dom';
import { Frequency } from '../api/standingOrders';
import { ErrorBanner } from '../components/ErrorBanner';
import { Spinner } from '../components/Spinner';
import { usePayees } from '../hooks/useProfile';
import { useCancelStandingOrder, useCreateStandingOrder, useStandingOrders } from '../hooks/useStandingOrders';
import { money, shortDate } from '../utils/format';
import { validateAmount, validateReference } from '../utils/validation';

const FREQUENCIES: { value: Frequency; label: string }[] = [
  { value: 'WEEKLY', label: 'Every week' },
  { value: 'MONTHLY', label: 'Every month' },
  { value: 'QUARTERLY', label: 'Every 3 months' },
  { value: 'ANNUAL', label: 'Every year' },
];

export default function StandingOrders() {
  const { accountId = '' } = useParams();
  const orders = useStandingOrders(accountId);
  const payees = usePayees();
  const create = useCreateStandingOrder(accountId);
  const cancel = useCancelStandingOrder(accountId);

  const [payeeId, setPayeeId] = useState('');
  const [amount, setAmount] = useState('');
  const [reference, setReference] = useState('');
  const [frequency, setFrequency] = useState<Frequency>('MONTHLY');
  const [firstPayment, setFirstPayment] = useState('');
  const [error, setError] = useState<string | null>(null);

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const problem = validateAmount(amount) ?? validateReference(reference);
    if (problem) {
      setError(problem.message);
      return;
    }
    if (!payeeId || !firstPayment) {
      setError('Choose a payee and the date of the first payment');
      return;
    }
    setError(null);
    create.mutate({ payeeId, amount: Number(amount), reference, frequency, firstPayment });
  };

  if (orders.isLoading) {
    return <Spinner />;
  }
  const payeeName = (id: string) => payees.data?.find((p) => p.payeeId === id)?.name ?? 'Unknown payee';

  return (
    <section>
      <h1>Standing orders</h1>
      <table className="payments">
        <thead>
          <tr>
            <th>To</th>
            <th>How often</th>
            <th>Next payment</th>
            <th className="num">Amount</th>
            <th />
          </tr>
        </thead>
        <tbody>
          {(orders.data ?? []).filter((o) => o.status === 'ACTIVE' || o.status === 'SUSPENDED').map((o) => (
            <tr key={o.standingOrderId}>
              <td>{payeeName(o.payeeId)}</td>
              <td>{FREQUENCIES.find((f) => f.value === o.frequency)?.label}</td>
              <td>
                {shortDate(o.nextPayment)}
                {o.status === 'SUSPENDED' && <span className="warning"> Paused after failed payments</span>}
              </td>
              <td className="num">{money(o.amount)}</td>
              <td>
                <button type="button" disabled={cancel.isPending} onClick={() => cancel.mutate(o.standingOrderId)}>
                  Cancel
                </button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      <h2>Set up a standing order</h2>
      <form onSubmit={submit} className="form">
        <label>
          Pay
          <select value={payeeId} onChange={(e) => setPayeeId(e.target.value)}>
            <option value="">Choose a payee</option>
            {(payees.data ?? []).map((p) => (
              <option key={p.payeeId} value={p.payeeId}>{p.name}</option>
            ))}
          </select>
        </label>
        <label>
          Amount (£)
          <input inputMode="decimal" value={amount} onChange={(e) => setAmount(e.target.value)} />
        </label>
        <label>
          Reference
          <input maxLength={18} value={reference} onChange={(e) => setReference(e.target.value)} />
        </label>
        <label>
          How often
          <select value={frequency} onChange={(e) => setFrequency(e.target.value as Frequency)}>
            {FREQUENCIES.map((f) => (
              <option key={f.value} value={f.value}>{f.label}</option>
            ))}
          </select>
        </label>
        <label>
          First payment
          <input type="date" value={firstPayment} onChange={(e) => setFirstPayment(e.target.value)} />
        </label>
        {error && <p className="field-error">{error}</p>}
        <ErrorBanner error={create.error} />
        <button type="submit" className="primary" disabled={create.isPending}>Set up standing order</button>
      </form>
    </section>
  );
}
