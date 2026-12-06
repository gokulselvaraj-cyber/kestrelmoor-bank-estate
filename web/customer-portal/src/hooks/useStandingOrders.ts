import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  cancelStandingOrder,
  createStandingOrder,
  listStandingOrders,
  NewStandingOrder,
} from '../api/standingOrders';

export function useStandingOrders(accountId: string) {
  return useQuery({ queryKey: ['standing-orders', accountId], queryFn: () => listStandingOrders(accountId) });
}

export function useCreateStandingOrder(accountId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (order: NewStandingOrder) => createStandingOrder(accountId, order),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['standing-orders', accountId] }),
  });
}

export function useCancelStandingOrder(accountId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (orderId: string) => cancelStandingOrder(accountId, orderId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['standing-orders', accountId] }),
  });
}
