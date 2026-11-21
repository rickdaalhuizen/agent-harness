import { toEuros } from "./legacy";

export function totalEuros(amounts: number[]): number {
  return amounts.reduce((sum, cents) => sum + toEuros(cents), 0);
}
