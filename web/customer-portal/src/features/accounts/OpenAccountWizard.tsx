import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { openAccount } from '../../api/accounts';
import { ProductCode } from '../../api/types';
import { ErrorBanner } from '../../components/ErrorBanner';
import { ProductPicker } from '../../components/ProductPicker';
import { StepIndicator } from '../../components/StepIndicator';
import { useProfile } from '../../hooks/useProfile';
import { t } from '../../i18n';
import { productName } from '../../utils/format';

const STEPS = ['Account', 'Your details', 'Check'];

export function OpenAccountWizard() {
  const [step, setStep] = useState(0);
  const [product, setProduct] = useState<ProductCode>();
  const [overdraft, setOverdraft] = useState('');
  const [error, setError] = useState<unknown>(null);
  const [busy, setBusy] = useState(false);
  const profile = useProfile();
  const navigate = useNavigate();
  const wantsOverdraft = product === 'CUR' || product === 'CPL' || product === 'STU';

  const submit = async () => {
    setBusy(true);
    setError(null);
    try {
      const account = await openAccount(product!, wantsOverdraft && overdraft ? Number(overdraft) : undefined);
      navigate(`/accounts/${account.accountId}`);
    } catch (e) {
      setError(e);
    } finally {
      setBusy(false);
    }
  };

  return (
    <section className="wizard">
      <h1>{t('dashboard.open')}</h1>
      <StepIndicator steps={STEPS} current={step} />

      {step === 0 && (
        <>
          <ProductPicker value={product} onChange={setProduct} />
          {wantsOverdraft && (
            <label>
              Arranged overdraft you would like (optional, £)
              <input inputMode="numeric" value={overdraft} onChange={(e) => setOverdraft(e.target.value)} />
            </label>
          )}
          <button type="button" className="primary" disabled={!product} onClick={() => setStep(1)}>
            {t('common.continue')}
          </button>
        </>
      )}

      {step === 1 && profile.data && (
        <>
          <p>We will open the account in the name of <strong>{profile.data.fullName}</strong>.</p>
          {profile.data.address && (
            <p className="muted">
              {profile.data.address.line1}, {profile.data.address.town} {profile.data.address.postcode}
            </p>
          )}
          {!profile.data.verified && (
            <p className="warning">We still need to confirm your identity. You can carry on, but we may contact you.</p>
          )}
          <button type="button" onClick={() => setStep(0)}>{t('common.back')}</button>
          <button type="button" className="primary" onClick={() => setStep(2)}>{t('common.continue')}</button>
        </>
      )}

      {step === 2 && product && (
        <>
          <p>You are opening a <strong>{productName(product)}</strong>.</p>
          <ErrorBanner error={error} />
          <button type="button" onClick={() => setStep(1)}>{t('common.back')}</button>
          <button type="button" className="primary" disabled={busy} onClick={submit}>Open account</button>
        </>
      )}
    </section>
  );
}
