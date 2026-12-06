import { validateAmount, validateReference, validateSortCode } from '../utils/validation';

describe('validation', () => {
  it('accepts pounds and pence', () => {
    expect(validateAmount('25.50')).toBeNull();
  });

  it('rejects three decimal places', () => {
    expect(validateAmount('1.234')?.field).toBe('amount');
  });

  it('rejects a long reference', () => {
    expect(validateReference('THIS REFERENCE IS TOO LONG')?.field).toBe('reference');
  });

  it('accepts a sort code with or without dashes', () => {
    expect(validateSortCode('40-12-61')).toBeNull();
    expect(validateSortCode('401261')).toBeNull();
  });
});
