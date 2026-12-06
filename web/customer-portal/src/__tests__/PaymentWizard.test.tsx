import { fireEvent, render, screen } from '@testing-library/react';
import { PaymentWizard } from '../features/payments/PaymentWizard';

vi.mock('../hooks/useProfile', () => ({
  usePayees: () => ({ isLoading: false, data: [{ payeeId: 'p-1', name: 'R Ingleby', sortCode: '401261',
    accountNumber: '87654321' }] }),
}));
vi.mock('../hooks/usePayments', () => ({
  useSendPayment: () => ({ mutate: vi.fn(), isPending: false, error: null, data: undefined }),
}));

const account = { accountId: 'KMA-0000000001', partyId: 'KMC-10000001', productCode: 'CUR' as const,
  sortCode: '401261', accountNumber: '12345678', status: 'ACTIVE', overdraftLimit: 0, openedAt: '2026-01-01' };

describe('PaymentWizard', () => {
  it('moves from payee to amount', () => {
    render(<PaymentWizard from={account} />);
    fireEvent.click(screen.getByText('R Ingleby'));
    expect(screen.getByText('How much?')).toBeTruthy();
  });

  it('shows an error for an amount with three decimals', () => {
    render(<PaymentWizard from={account} />);
    fireEvent.click(screen.getByText('R Ingleby'));
    fireEvent.change(screen.getAllByRole('textbox')[0], { target: { value: '1.234' } });
    fireEvent.change(screen.getAllByRole('textbox')[1], { target: { value: 'RENT' } });
    fireEvent.click(screen.getByText('Continue'));
    expect(screen.getByText(/pounds and pence/)).toBeTruthy();
  });
});
