import { useState } from 'react'
import Icon from '../components/Icon'
import { PAYMENTS, orderState, xaf, zoneById } from '../data'
import type { Order } from '../types'

type Props = {
  orders: Order[]
  onStep: (id: string, step: number) => void
}

export default function RiderScreen({ orders, onStep }: Props) {
  const [online, setOnline] = useState(true)

  // The list is newest first, so the first live order is the newest one.
  const order = orders.find((o) => orderState(o) === 'live') ?? null
  const done = orders.filter((o) => orderState(o) === 'delivered')
  const earned = done.reduce((sum, o) => sum + o.fee, 0)

  const place = order?.kind === 'Gas' ? 'the depot' : order?.kind === 'Parcel' ? 'the pickup point' : 'the vendor'

  return (
    <div className="body rider">
      <div className="rider__head">
        <span className="avatar">
          <Icon name="user" size={20} />
        </span>
        <div className="rider__id">
          <p className="rider__name">LimbeDrop</p>
          <p className="muted">Rider · Frank</p>
        </div>
        <button className={`online ${online ? 'is-on' : ''}`} onClick={() => setOnline((o) => !o)}>
          {online ? 'ONLINE' : 'OFFLINE'}
        </button>
      </div>

      <div className="card today">
        <p className="card__label">Today</p>
        <p className="today__value">{xaf(earned)}</p>
        <p className="muted">
          {done.length} completed trip{done.length === 1 ? '' : 's'}
        </p>
      </div>

      {!online && <p className="note note--warn">You are offline. Dispatch will not send new orders.</p>}

      {online && !order && (
        <p className="note">
          <Icon name="check" size={15} /> No live orders. A new order from the customer app shows here.
        </p>
      )}

      {online && order && (
        <>
          <p className="eyebrow">
            {order.step === 0 ? 'NEW ORDER' : 'LIVE ORDER'} — {order.kind}
          </p>

          <div className={`card offer ${order.step > 0 ? 'is-taken' : ''}`}>
            <div className="offer__row">
              <span className="dot dot--green" />
              <div>
                <p className="offer__label">Pickup</p>
                <p className="offer__value">{order.pickup}</p>
              </div>
            </div>
            <div className="offer__row">
              <span className="dot dot--red" />
              <div>
                <p className="offer__label">Drop-off</p>
                <p className="offer__value">{zoneById(order.zoneId).name}</p>
              </div>
            </div>

            <div className="offer__items">
              <p className="offer__label">Items</p>
              <p className="offer__value">
                {order.lines.length > 0 ? order.lines.map((l) => l.name).join(', ') : order.note}
              </p>
            </div>

            <div className="offer__earn">
              <div>
                <p className="offer__label">Earn</p>
                <p className="offer__gain">{xaf(order.fee)}</p>
              </div>
              <div className="offer__collect">
                <p className="offer__label">{order.payment === 'cash' ? 'To collect' : 'Paid by'}</p>
                <p className="offer__value">
                  {order.payment === 'cash' ? xaf(order.total) : PAYMENTS[order.payment]}
                </p>
              </div>
            </div>

            {order.step === 0 && (
              <button className="btn" onClick={() => onStep(order.id, 1)}>
                Accept Order
              </button>
            )}
            {order.step === 1 && (
              <button className="btn" onClick={() => onStep(order.id, 2)}>
                Mark picked up at {place}
              </button>
            )}
            {order.step >= 2 && (
              <button className="btn" onClick={() => onStep(order.id, 4)}>
                Mark delivered
                {order.payment === 'cash' ? ` · collect ${xaf(order.total)}` : ''}
              </button>
            )}
          </div>

          <div className="actions">
            <a className="btn btn--outline" href="tel:+237675221100">
              <Icon name="phone" size={17} /> Call Customer
            </a>
            <a className="btn btn--outline" href="tel:+237677334455">
              <Icon name="store" size={17} /> Call Vendor
            </a>
          </div>
        </>
      )}
    </div>
  )
}
