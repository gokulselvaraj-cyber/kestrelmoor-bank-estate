const gbp = new Intl.NumberFormat('en-GB', { style: 'currency', currency: 'GBP' });

export function money(amount: number, currency = 'GBP'): string {
  if (currency === 'GBP') {
    return gbp.format(amount);
  }
  return new Intl.NumberFormat('en-GB', { style: 'currency', currency }).format(amount);
}

export function sortCode(raw: string): string {
  const digits = raw.replace(/\D/g, '');
  return digits.length === 6 ? `${digits.slice(0, 2)}-${digits.slice(2, 4)}-${digits.slice(4)}` : raw;
}

export function maskAccountNumber(accountNumber: string): string {
  return `••••${accountNumber.slice(-4)}`;
}

export function shortDate(iso: string): string {
  return new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
}

export function productName(code: string): string {
  const names: Record<string, string> = {
    CUR: 'Current Account', CPL: 'Current Plus', STU: 'Student Account', SAV: 'Easy Saver',
    ISA: 'Cash ISA', FIX: 'Fixed Saver 1 Year', BUS: 'Business Current', JNR: 'Junior Saver',
  };
  return names[code] ?? code;
}
