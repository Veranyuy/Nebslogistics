import type { Order } from './types'

const KEY = 'limbedrop.orders.v1'

export function loadOrders(): Order[] {
  try {
    const raw = localStorage.getItem(KEY)
    if (!raw) return []
    const data: unknown = JSON.parse(raw)
    return Array.isArray(data) ? (data as Order[]) : []
  } catch {
    return []
  }
}

export function saveOrders(orders: Order[]) {
  try {
    localStorage.setItem(KEY, JSON.stringify(orders))
  } catch {
    // Storage is full or blocked. Keep the app working without saving.
  }
}
