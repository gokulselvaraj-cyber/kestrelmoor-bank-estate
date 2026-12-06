import { ProductCode } from '../api/types';
import { productName } from '../utils/format';

const OFFERED: { code: ProductCode; blurb: string }[] = [
  { code: 'CUR', blurb: 'Everyday banking with a contactless debit card.' },
  { code: 'CPL', blurb: 'Earns 1.00% AER on balances up to £5,000.' },
  { code: 'STU', blurb: 'Interest-free arranged overdraft up to £2,000 for students.' },
  { code: 'SAV', blurb: 'Instant access savings, 3.25% AER variable.' },
  { code: 'ISA', blurb: 'Tax-free savings, 3.90% AER variable. One per tax year.' },
  { code: 'FIX', blurb: '4.40% AER fixed for 12 months. No withdrawals.' },
];

export function ProductPicker({ value, onChange }: { value?: ProductCode; onChange: (p: ProductCode) => void }) {
  return (
    <fieldset className="product-picker">
      <legend>Choose an account</legend>
      {OFFERED.map((p) => (
        <label key={p.code} className={value === p.code ? 'selected' : ''}>
          <input type="radio" name="product" value={p.code} checked={value === p.code}
            onChange={() => onChange(p.code)} />
          <strong>{productName(p.code)}</strong>
          <span className="muted">{p.blurb}</span>
        </label>
      ))}
    </fieldset>
  );
}
