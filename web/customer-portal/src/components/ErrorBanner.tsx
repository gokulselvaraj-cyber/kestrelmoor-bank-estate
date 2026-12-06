import { ApiError } from '../api/client';

const MESSAGES: Record<string, string> = {
  DAILY_LIMIT: 'This payment would take you over your daily payment limit.',
  SINGLE_LIMIT: 'This payment is over the most you can send in one go.',
  POSSIBLE_DUPLICATE: 'You sent the same amount to this payee a few minutes ago. Send it again?',
  KYC_NOT_PASSED: 'We need to check some details before you can open this account.',
  PRODUCT_NOT_ALLOWED: 'You already have this type of account.',
  UPSTREAM_TIMEOUT: 'This is taking longer than usual. Please try again.',
};

export function ErrorBanner({ error }: { error: unknown }) {
  if (!error) {
    return null;
  }
  const code = error instanceof ApiError ? error.code : 'UNKNOWN';
  return (
    <div className="error-banner" role="alert">
      {MESSAGES[code] ?? 'Something went wrong. Please try again.'}
    </div>
  );
}
