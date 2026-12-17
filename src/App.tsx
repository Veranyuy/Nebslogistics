import { useEffect, useState } from 'react'
import Nav from './components/Nav'
import Home from './screens/Home'
import Vendor from './screens/Vendor'
import Gas from './screens/Gas'
import Parcel from './screens/Parcel'
import Review from './screens/Review'
import OrderDetail from './screens/OrderDetail'
import Orders from './screens/Orders'
import Rider from './screens/Rider'
import { linesTotal, vendorById, xaf, zoneById } from './data'
import { loadOrders, saveOrders } from './storage'
import type { CartLine, Draft, Order, OrderKind, Payment, Screen } from './types'

const NAV_SCREENS: Screen[] = ['home', 'review', 'order', 'orders', 'rider']

export default function App() {
  const [screen, setScreen] = useState<Screen>('home')
  const [vendorId, setVendorId] = useState('half-mile')
  const [draft, setDraft] = useState<Draft | null>(null)
  const [orders, setOrders] = useState<Order[]>(loadOrders)
  const [activeId, setActiveId] = useState<string | null>(null)
  const [zoneId, setZoneId] = useState('mile-4')
  const [payment, setPayment] = useState<Payment>('mtn')

  useEffect(() => {
    saveOrders(orders)
  }, [orders])

  const lines = draft?.lines ?? []
  const cartCount = lines.reduce((sum, l) => sum + l.qty, 0)
  const cartTotal = linesTotal(lines)
  const activeOrder = orders.find((o) => o.id === activeId) ?? null

  function addLines(kind: OrderKind, pickup: string, newLines: CartLine[]) {
    setDraft((prev) => {
      const merged = prev ? prev.lines.map((l) => ({ ...l })) : []
      for (const line of newLines) {
        const i = merged.findIndex((l) => l.id === line.id)
        if (i >= 0) merged[i] = { ...merged[i], qty: merged[i].qty + line.qty }
        else merged.push({ ...line })
      }
      return { kind, pickup, lines: merged }
    })
  }

  function startParcel(pickup: string, note: string, dropZone: string) {
    setDraft({ kind: 'Parcel', pickup, note, lines: [] })
    setZoneId(dropZone)
    setScreen('review')
  }

  function placeOrder() {
    if (!draft) return
    const zone = zoneById(zoneId)
    const order: Order = {
      id: `LD-${4820 + orders.length}`,
      kind: draft.kind,
      pickup: draft.pickup,
      note: draft.note,
      zoneId,
      lines: draft.lines,
      fee: zone.fee,
      total: linesTotal(draft.lines) + zone.fee,
      payment,
      placedAt: Date.now(),
      step: 0,
    }
    setOrders((prev) => [order, ...prev])
    setActiveId(order.id)
    setDraft(null)
    setScreen('order')
  }

  function setOrderStep(id: string, step: number) {
    setOrders((prev) => prev.map((o) => (o.id === id ? { ...o, step: Math.min(4, step) } : o)))
  }

  function openOrder(id: string) {
    setActiveId(id)
    setScreen('order')
  }

  function cancelOrder(id: string) {
    setOrders((prev) => prev.map((o) => (o.id === id ? { ...o, cancelledAt: Date.now() } : o)))
  }

  function reorder(id: string) {
    const old = orders.find((o) => o.id === id)
    if (!old) return
    setDraft({ kind: old.kind, pickup: old.pickup, note: old.note, lines: old.lines })
    setZoneId(old.zoneId)
    setScreen('review')
  }

  const showCart = (screen === 'vendor' || screen === 'gas') && cartCount > 0

  return (
    <div className="stage">
      <header className="stage__head">
        <p className="stage__brand">
          LIMBEDROP
          <span className="stage__bike">
            <svg width="30" height="22" viewBox="0 0 34 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
              <circle cx="7.5" cy="17" r="4.2" />
              <circle cx="27" cy="17" r="4.2" />
              <path d="M7.5 17l6-9h6l4.5 9M13.5 8l-2-4H7.5" />
              <path d="M14.5 3.5h7.5" />
            </svg>
          </span>
        </p>
        <p className="stage__tag">Food · Cooking Gas · Groceries · Parcels — Limbe, Cameroon</p>
      </header>

      <div className="phone">
        <div className="phone__screen">
          <div className="statusbar">
            <span>9:41</span>
            <span className="statusbar__right">
              <span className="signal">
                <i />
                <i />
                <i />
                <i />
              </span>
              <span className="battery" />
            </span>
          </div>

          {screen === 'home' && (
            <Home
              onOpenVendor={(id) => {
                setVendorId(id)
                setScreen('vendor')
              }}
              onOpenGas={() => setScreen('gas')}
              onOpenParcel={() => setScreen('parcel')}
            />
          )}

          {screen === 'vendor' && (
            <Vendor
              vendor={vendorById(vendorId)}
              onBack={() => setScreen('home')}
              onAdd={(line) =>
                addLines(
                  vendorId === 'bota-market' ? 'Groceries' : 'Food',
                  `${vendorById(vendorId).name}, ${vendorById(vendorId).zone}`,
                  [line],
                )
              }
            />
          )}

          {screen === 'gas' && (
            <Gas onBack={() => setScreen('home')} onAdd={(newLines, pickup) => addLines('Gas', pickup, newLines)} />
          )}

          {screen === 'parcel' && <Parcel onBack={() => setScreen('home')} onRequest={startParcel} />}

          {screen === 'review' && draft && (
            <Review
              draft={draft}
              zoneId={zoneId}
              onZone={setZoneId}
              payment={payment}
              onPayment={setPayment}
              onPlace={placeOrder}
            />
          )}

          {screen === 'order' && activeOrder && (
            <OrderDetail
              order={activeOrder}
              onStep={() => setOrderStep(activeOrder.id, activeOrder.step + 1)}
              onBack={() => setScreen('orders')}
            />
          )}

          {screen === 'orders' && (
            <Orders
              orders={orders}
              onOpen={openOrder}
              onCancel={cancelOrder}
              onReorder={reorder}
              onHome={() => setScreen('home')}
            />
          )}

          {screen === 'rider' && <Rider orders={orders} onStep={setOrderStep} />}

          {showCart && (
            <div className="cartbar">
              <span className="cartbar__text">
                {cartCount} item{cartCount > 1 ? 's' : ''} · {xaf(cartTotal)}
              </span>
              <button className="btn btn--sm" onClick={() => setScreen('review')}>
                View Order
              </button>
            </div>
          )}

          {NAV_SCREENS.includes(screen) && (
            <Nav
              current={screen === 'rider' ? 'rider' : screen === 'home' ? 'home' : 'orders'}
              onSelect={(tab) => setScreen(tab === 'home' ? 'home' : tab === 'orders' ? 'orders' : 'rider')}
            />
          )}
        </div>
      </div>

      <p className="stage__hint">Tap a service to start. Orders, gas swap, parcel and the rider dashboard all work.</p>
    </div>
  )
}
