export type Invoice = {
  id: string;
  number: string;
  customer: string;
  amountCents: number;
  dueDate: string;
};

export async function fetchInvoices(): Promise<Invoice[]> {
  const res = await fetch("/api/invoices");
  if (!res.ok) throw new Error(`GET /api/invoices ${res.status}`);
  return res.json();
}
