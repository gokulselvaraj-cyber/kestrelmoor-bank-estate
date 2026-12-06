import { Payee } from '../api/types';
import { usePayees } from '../hooks/useProfile';
import { maskAccountNumber, sortCode } from '../utils/format';
import { Spinner } from './Spinner';

export function PayeePicker({ value, onChange }: { value?: string; onChange: (p: Payee) => void }) {
  const { data, isLoading } = usePayees();
  if (isLoading) {
    return <Spinner />;
  }
  return (
    <ul className="payee-list">
      {(data ?? []).map((p) => (
        <li key={p.payeeId}>
          <button type="button" className={value === p.payeeId ? 'selected' : ''} onClick={() => onChange(p)}>
            <strong>{p.name}</strong>
            <span className="muted">
              {sortCode(p.sortCode)} {maskAccountNumber(p.accountNumber)}
            </span>
          </button>
        </li>
      ))}
    </ul>
  );
}
