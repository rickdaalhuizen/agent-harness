export type Line = { priceCents: number, quantity: number }

export function subtotal(lines: Line[]): number {
    return lines.reduce((sum, line) => sum + line.priceCents * line.quantity, 0)
}

export function withVat(cents: number): number {
    return Math.round(cents * 1.21)
}

export function formatTotal(cents: number): string {
    return new Intl.NumberFormat('en-US', { style: 'currency', currency: 'EUR' }).format(cents / 100)
}
