import { Spinner } from '../components/Spinner';
import { usePayees } from '../hooks/useProfile';
import { maskAccountNumber, sortCode } from '../utils/format';

export default function Payees() {
  const { data, isLoading } = usePayees();
  if (isLoading) {
    return <Spinner />;
  }
  return (
    <section>
      <h1>Your payees</h1>
      <p className="muted">
        To add a new payee, use the Kestrelmoor app or call us. For your security we do not add payees online.
      </p>
      <ul className="payee-list">
        {(data ?? []).map((p) => (
          <li key={p.payeeId}>
            <strong>{p.name}</strong>
            <span className="muted">
              {' '}
              {sortCode(p.sortCode)} {maskAccountNumber(p.accountNumber)}
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}
