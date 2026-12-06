export interface FieldError {
  field: string;
  message: string;
}

export function validateAmount(raw: string): FieldError | null {
  if (!/^\d+(\.\d{1,2})?$/.test(raw.trim())) {
    return { field: 'amount', message: 'Enter an amount in pounds and pence, for example 25.50' };
  }
  const value = Number(raw);
  if (value <= 0) {
    return { field: 'amount', message: 'The amount must be more than £0.00' };
  }
  return null;
}

export function validateReference(raw: string): FieldError | null {
  if (raw.trim().length === 0) {
    return { field: 'reference', message: 'Enter a reference so the payee knows who the payment is from' };
  }
  if (raw.length > 18) {
    return { field: 'reference', message: 'The reference must be 18 characters or fewer' };
  }
  if (!/^[A-Za-z0-9 .\-/&]+$/.test(raw)) {
    return { field: 'reference', message: 'Use letters, numbers, spaces and . - / & only' };
  }
  return null;
}

export function validateSortCode(raw: string): FieldError | null {
  return /^\d{2}-?\d{2}-?\d{2}$/.test(raw.trim())
    ? null
    : { field: 'sortCode', message: 'Enter a 6 digit sort code, like 40-12-61' };
}
