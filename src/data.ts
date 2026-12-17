import type { CartLine, Order, Payment } from './types'

export type Dish = {
  id: string
  name: string
  price: number
  category: string
  img: string
}

export type Vendor = {
  id: string
  name: string
  zone: string
  rating: number
  orders: string
  img: string
  dishes: Dish[]
}

export const VENDORS: Vendor[] = [
  {
    id: 'half-mile',
    name: 'Half Mile Kitchen & Grill',
    zone: 'Half Mile',
    rating: 4.8,
    orders: '410+ orders',
    img: '/img/vendors/half-mile.jpg',
    dishes: [
      { id: 'roasted-fish', name: 'Roasted Fish with Plantains', price: 4000, category: 'Local Specialties', img: '/img/dishes/roasted-fish.jpg' },
      { id: 'ndole', name: 'Ndole with Miondo & Beef', price: 3500, category: 'Local Specialties', img: '/img/dishes/ndole.jpg' },
      { id: 'achou', name: 'Achou & Yellow Soup', price: 3000, category: 'Local Specialties', img: '/img/dishes/achou.jpg' },
      { id: 'fried-rice', name: 'Fried Rice & Grilled Chicken', price: 2500, category: 'Fast Food', img: '/img/dishes/fried-rice.jpg' },
      { id: 'soya', name: 'Soya Skewers (5 pcs)', price: 2000, category: 'Fast Food', img: '/img/dishes/soya.jpg' },
      { id: 'puff', name: 'Puff-Puff (6 pcs)', price: 1000, category: 'Fast Food', img: '/img/dishes/puff.jpg' },
      { id: 'malta', name: 'Malta Guinness', price: 1000, category: 'Drinks', img: '/img/dishes/malta.jpg' },
      { id: 'water', name: 'Bottled Water 50cl', price: 500, category: 'Drinks', img: '/img/dishes/water.jpg' },
    ],
  },
  {
    id: 'down-beach',
    name: 'Down Beach Grill',
    zone: 'Down Beach',
    rating: 4.6,
    orders: '320+ orders',
    img: '/img/vendors/down-beach.jpg',
    dishes: [
      { id: 'bar-fish', name: 'Grilled Bar Fish', price: 4500, category: 'Local Specialties', img: '/img/dishes/bar-fish.jpg' },
      { id: 'grill-chicken', name: 'Grilled Chicken & Plantain', price: 3500, category: 'Fast Food', img: '/img/dishes/grill-chicken.jpg' },
      { id: 'prawns', name: 'Prawns & Chips', price: 4000, category: 'Fast Food', img: '/img/dishes/prawns.jpg' },
      { id: 'bissap', name: 'Bissap Juice', price: 800, category: 'Drinks', img: '/img/dishes/bissap.jpg' },
    ],
  },
  {
    id: 'nama',
    name: 'Mama Ngeme Chop House',
    zone: 'Ngeme',
    rating: 4.7,
    orders: '280+ orders',
    img: '/img/vendors/nama.jpg',
    dishes: [
      { id: 'eru', name: 'Eru & Water Fufu', price: 2500, category: 'Local Specialties', img: '/img/dishes/eru.jpg' },
      { id: 'koki', name: 'Koki Beans & Plantain', price: 2000, category: 'Local Specialties', img: '/img/dishes/koki.jpg' },
      { id: 'kati-kati', name: 'Kati Kati with Beef', price: 3000, category: 'Local Specialties', img: '/img/dishes/kati-kati.jpg' },
      { id: 'puff-2', name: 'Puff-Puff (6 pcs)', price: 1000, category: 'Fast Food', img: '/img/dishes/puff.jpg' },
    ],
  },
  {
    id: 'bota-market',
    name: 'Bota Fresh Market',
    zone: 'Bota',
    rating: 4.5,
    orders: '190+ orders',
    img: '/img/vendors/bota-market.jpg',
    dishes: [
      { id: 'tomatoes', name: 'Fresh Tomatoes (basket)', price: 1500, category: 'Provisions', img: '/img/dishes/tomatoes.jpg' },
      { id: 'rice', name: 'Rice 5 kg', price: 6000, category: 'Provisions', img: '/img/dishes/rice.jpg' },
      { id: 'oil', name: 'Cooking Oil 1 L', price: 1800, category: 'Provisions', img: '/img/dishes/oil.jpg' },
      { id: 'water-pack', name: 'Bottled Water (12 pack)', price: 2400, category: 'Drinks', img: '/img/dishes/water-pack.jpg' },
      { id: 'detergent', name: 'Detergent 1 kg', price: 1200, category: 'Household', img: '/img/dishes/detergent.jpg' },
      { id: 'onions', name: 'Onions (basket)', price: 1300, category: 'Provisions', img: '/img/dishes/onions.jpg' },
    ],
  },
]

export function vendorById(id: string): Vendor {
  return VENDORS.find((v) => v.id === id) ?? VENDORS[0]
}

export type Zone = { id: string; name: string; fee: number }

export const ZONES: Zone[] = [
  { id: 'half-mile', name: 'Half Mile', fee: 800 },
  { id: 'down-beach', name: 'Down Beach', fee: 700 },
  { id: 'mile-1', name: 'Mile 1', fee: 900 },
  { id: 'mile-2', name: 'Mile 2', fee: 1000 },
  { id: 'mile-4', name: 'Mile 4', fee: 1200 },
  { id: 'bota', name: 'Bota', fee: 1000 },
  { id: 'ngeme', name: 'Ngeme', fee: 1500 },
]

export function zoneById(id: string): Zone {
  return ZONES.find((z) => z.id === id) ?? ZONES[0]
}

export type GasBrand = { id: string; name: string; img: string }

export const GAS_BRANDS: GasBrand[] = [
  { id: 'tradex', name: 'Tradex', img: '/img/gas/tradex.jpg' },
  { id: 'total', name: 'TotalEnergies', img: '/img/gas/total.jpg' },
  { id: 'bocom', name: 'BOCOM', img: '/img/gas/bocom.jpg' },
  { id: 'sctm', name: 'SCTM', img: '/img/gas/sctm.jpg' },
  { id: 'glocal', name: 'Glocal Gaz', img: '/img/gas/glocal.jpg' },
]

export type GasSize = { id: string; label: string; note: string; price: number }

export const GAS_SIZES: GasSize[] = [
  { id: '6', label: '6 kg', note: 'Small', price: 3200 },
  { id: '12.5', label: '12.5 kg', note: 'Standard', price: 6500 },
]

export const NEW_CYLINDER_EXTRA = 22000

export const PAYMENT_IDS: Payment[] = ['mtn', 'orange', 'cash']

export const PAYMENTS: Record<Payment, string> = {
  mtn: 'MTN MoMo',
  orange: 'Orange Money',
  cash: 'Cash',
}

export const xaf = (n: number) => `${n.toLocaleString('en-US')} XAF`

export const linesTotal = (lines: CartLine[]) => lines.reduce((sum, l) => sum + l.price * l.qty, 0)

export type OrderState = 'live' | 'delivered' | 'cancelled'

export const orderState = (order: Order): OrderState =>
  order.cancelledAt ? 'cancelled' : order.step >= 4 ? 'delivered' : 'live'
