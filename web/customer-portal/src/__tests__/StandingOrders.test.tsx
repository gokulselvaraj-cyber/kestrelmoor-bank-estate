import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, screen } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import StandingOrders from '../pages/StandingOrders';

vi.mock('../hooks/useStandingOrders', () => ({
  useStandingOrders: () => ({
    isLoading: false,
    data: [{ standingOrderId: 'so-1', payeeId: 'p-1', amount: 450, reference: 'RENT', frequency: 'MONTHLY',
      nextPayment: '2027-01-01', status: 'ACTIVE' }],
  }),
  useCreateStandingOrder: () => ({ mutate: vi.fn(), isPending: false, error: null }),
  useCancelStandingOrder: () => ({ mutate: vi.fn(), isPending: false }),
}));
vi.mock('../hooks/useProfile', () => ({
  usePayees: () => ({ data: [{ payeeId: 'p-1', name: 'Landlord Ltd', sortCode: '401261', accountNumber: '12345678' }] }),
}));

describe('StandingOrders page', () => {
  it('lists an active standing order with the payee name', () => {
    render(
      <QueryClientProvider client={new QueryClient()}>
        <MemoryRouter initialEntries={['/accounts/KMA-0000000001/standing-orders']}>
          <Routes>
            <Route path="/accounts/:accountId/standing-orders" element={<StandingOrders />} />
          </Routes>
        </MemoryRouter>
      </QueryClientProvider>,
    );
    expect(screen.getByText('Every month')).toBeTruthy();
    expect(screen.getAllByText('Landlord Ltd').length).toBeGreaterThan(0);
  });
});
