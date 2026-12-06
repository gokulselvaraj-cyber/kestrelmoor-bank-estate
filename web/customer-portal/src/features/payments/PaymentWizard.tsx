import { useState } from 'react';
import { Account, Payee } from '../../api/types';
import { ErrorBanner } from '../../components/ErrorBanner';
import { PayeePicker } from '../../components/PayeePicker';
import { StepIndicator } from '../../components/StepIndicator';
import { useSendPayment } from '../../hooks/usePayments';
import { t } from '../../i18n';
import { money } from '../../utils/format';
import { newIdempotencyKey } from '../../utils/ids';
import { FieldError, validateAmount, validateReference } from '../../utils/validation';

const STEPS = ['Payee', 'Amount', 'Check', 'Done'];

export function PaymentWizard({ from }: { from: Account }) {
  const [step, setStep] = useState(0);
  const [payee, setPayee] = useState<Payee | null>(null);
  const [amount, setAmount] = useState('');
  const [reference, setReference] = useState('');
  const [errors, setErrors] = useState<FieldError[]>([]);
  const [key] = useState(newIdempotencyKey);
  const send = useSendPayment();

  const nextFromAmount = () => {
    const found = [validateAmount(amount), validateReference(reference)].filter(Boolean) as FieldError[];
    setErrors(found);
    if (found.length === 0) {
      setStep(2);
    }
  };

  const confirm = (confirmedDuplicate = false) => {
    send.mutate(
      {
        payment: {
          accountId: from.accountId,
          payeeId: payee!.payeeId,
          amount: Number(amount),
          currency: 'GBP',
          reference,
          confirmedDuplicate,
        },
        key,
      },
      { onSuccess: () => setStep(3) },
    );
  };

  return (
    <section className="wizard">
      <h1>{t('payment.title')}</h1>
      <StepIndicator steps={STEPS} current={step} />

      {step === 0 && (
        <>
          <h2>{t('payment.payee')}</h2>
          <PayeePicker value={payee?.payeeId} onChange={(p) => { setPayee(p); setStep(1); }} />
        </>
      )}

      {step === 1 && (
        <>
          <h2>{t('payment.amount')}</h2>
          <label>
            Amount (£)
            <input inputMode="decimal" value={amount} onChange={(e) => setAmount(e.target.value)} />
          </label>
          <label>
            Reference
            <input maxLength={18} value={reference} onChange={(e) => setReference(e.target.value)} />
          </label>
          {errors.map((e) => (
            <p key={e.field} className="field-error">{e.message}</p>
          ))}
          <button type="button" onClick={() => setStep(0)}>{t('common.back')}</button>
          <button type="button" className="primary" onClick={nextFromAmount}>{t('common.continue')}</button>
        </>
      )}

      {step === 2 && payee && (
        <>
          <h2>{t('payment.review')}</h2>
          <dl className="review">
            <dt>To</dt>
            <dd>{payee.name}</dd>
            <dt>Amount</dt>
            <dd>{money(Number(amount))}</dd>
            <dt>Reference</dt>
            <dd>{reference}</dd>
          </dl>
          <ErrorBanner error={send.error} />
          <button type="button" onClick={() => setStep(1)}>{t('common.back')}</button>
          <button type="button" className="primary" disabled={send.isPending} onClick={() => confirm()}>
            {t('payment.confirm')}
          </button>
        </>
      )}

      {step === 3 && send.data && (
        <div className="done">
          <h2>{send.data.status === 'REVIEW' ? t('payment.review_queue') : t('payment.sent')}</h2>
          <p>{money(send.data.amount)} to {payee?.name}</p>
        </div>
      )}
    </section>
  );
}
