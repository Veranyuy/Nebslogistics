export type Screen = 'home' | 'vendor' | 'gas' | 'parcel' | 'review' | 'order' | 'orders' | 'rider'

export type OrderKind = 'Food' | 'Groceries' | 'Gas' | 'Parcel'

export type CartLine = {
  id: string
  name: string
  price: number
  qty: number
}

export type Draft = {
  kind: OrderKind
  pickup: string
  note?: string
  lines: CartLine[]
}

export type Payment = 'mtn' | 'orange' | 'cash'

export type Order = {
  id: string
  kind: OrderKind
  pickup: string
  note?: string
  zoneId: string
  lines: CartLine[]
  fee: number
  total: number
  payment: Payment
  placedAt: number
  step: number
  cancelledAt?: number
}
