import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { listPayments, NewPayment, sendPayment } from '../api/payments';

export function usePayments(accountId: string) {
  return useQuery({ queryKey: ['payments', accountId], queryFn: () => listPayments(accountId) });
}

export function useSendPayment() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ payment, key }: { payment: NewPayment; key: string }) => sendPayment(payment, key),
    onSuccess: (_data, vars) => {
      qc.invalidateQueries({ queryKey: ['payments', vars.payment.accountId] });
      qc.invalidateQueries({ queryKey: ['balance', vars.payment.accountId] });
    },
  });
}
