export type ProductCode = 'CUR' | 'CPL' | 'STU' | 'SAV' | 'ISA' | 'FIX' | 'BUS' | 'JNR';

export interface Account {
  accountId: string;
  partyId: string;
  productCode: ProductCode;
  sortCode: string;
  accountNumber: string;
  status: string;
  overdraftLimit: number;
  openedAt: string;
}

export interface Balance {
  accountId: string;
  ledgerBalance: number;
  heldAmount: number;
  availableBalance: number;
  currency: string;
  asAt: string;
}

export interface Payment {
  paymentId: string;
  accountId: string;
  payeeId: string;
  amount: number;
  currency: string;
  reference: string;
  status: 'RECEIVED' | 'REVIEW' | 'PENDING' | 'SETTLED' | 'REJECTED' | 'FAILED';
  reasonCode?: string;
  valueDate: string;
  createdAt: string;
}

export interface Payee {
  payeeId: string;
  name: string;
  sortCode: string;
  accountNumber: string;
}

export interface Profile {
  customerId: string;
  fullName: string;
  email: string;
  mobilePhone: string;
  address?: { line1: string; line2?: string; town: string; postcode: string; country: string };
  verified: boolean;
}

export interface StatementSummary {
  statementId: string;
  periodStart: string;
  periodEnd: string;
  pageCount: number;
  downloadPath: string;
}
