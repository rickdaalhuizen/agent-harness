export function formatMoney(cents: number): string {
  return (cents / 100).toFixed(2);
}

export function toEuros(cents: number): number {
  return cents / 100;
}

export const UNUSED_LIMIT = 50;
