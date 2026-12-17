import Icon from '../components/Icon'
import { PAYMENTS, orderState, xaf, zoneById } from '../data'
import type { Order } from '../types'

type Props = {
  order: Order
  onStep: () => void
  onBack: () => void
}

const clock = (ts: number) =>
  new Date(ts).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit', hour12: true })

export default function OrderDetailScreen({ order, onStep, onBack }: Props) {
  const zone = zoneById(order.zoneId)
  const step = order.step
  const state = orderState(order)
  const pickupLabel = order.kind === 'Parcel' ? 'Rider collected the parcel' : order.pickup

  const steps = [
    { label: 'Order Placed', detail: `Paid with ${PAYMENTS[order.payment]}`, time: clock(order.placedAt) },
    { label: 'Rider Accepted', detail: 'Assigned: Frank · Bike #LD-042', time: clock(order.placedAt + 3 * 60000) },
    {
      label: order.kind === 'Gas' ? 'At Gas Depot' : order.kind === 'Parcel' ? 'Picked Up' : 'At Vendor',
      detail: pickupLabel,
      time: clock(order.placedAt + 11 * 60000),
    },
    {
      label: `On the Way to ${zone.name}`,
      detail: 'Rider is riding to your landmark',
      time: clock(order.placedAt + 16 * 60000),
    },
    { label: 'Delivered', detail: 'Handed over to you', time: clock(order.placedAt + 21 * 60000) },
  ]

  return (
    <div className="body status">
      <div className="status__head">
        <button className="iconbtn iconbtn--plain" onClick={onBack} aria-label="Back to orders">
          <Icon name="back" size={20} />
        </button>
        <div className="status__headtext">
          <p className="muted">
            {order.kind} order · #{order.id}
          </p>
          <h1 className="status__title">Order Status</h1>
        </div>
        <span
          className={`tag ${state === 'delivered' ? 'tag--done' : ''} ${state === 'cancelled' ? 'tag--off' : ''}`}
        >
          {state === 'delivered' ? 'Delivered' : state === 'cancelled' ? 'Cancelled' : 'Live'}
        </span>
      </div>

      <div className="card pad">
        <p className="card__label">Order summary</p>
        {order.lines.map((line) => (
          <div key={line.id} className="sumrow">
            <span>
              {line.qty > 1 ? `${line.qty} × ` : ''}
              {line.name}
            </span>
            <span>{xaf(line.price * line.qty)}</span>
          </div>
        ))}
        {order.note && (
          <div className="sumrow sumrow--muted">
            <span>Details</span>
            <span>{order.note}</span>
          </div>
        )}
        <div className="sumrow">
          <span>Delivery to {zone.name}</span>
          <span>{xaf(order.fee)}</span>
        </div>
        <div className="sumrow sumrow--total">
          <span>Total</span>
          <span>{xaf(order.total)}</span>
        </div>
        <div className="sumrow sumrow--muted">
          <span>Payment</span>
          <span>{PAYMENTS[order.payment]}</span>
        </div>
      </div>

      <div className="timeline">
        {steps.map((s, i) => {
          const reached = i < step
          const active = i === step
          return (
            <div key={s.label} className={`tl ${reached ? 'is-done' : ''} ${active ? 'is-active' : ''}`}>
              <span className="tl__dot">{reached ? <Icon name="check" size={12} /> : null}</span>
              <div className="tl__main">
                <p className="tl__label">{s.label}</p>
                {reached && s.detail && <p className="tl__detail">{s.detail}</p>}
              </div>
              <span className="tl__time">{reached || active ? s.time : ''}</span>
            </div>
          )
        })}
      </div>

      {order.cancelledAt && <p className="note note--warn">Order cancelled at {clock(order.cancelledAt)}.</p>}

      {state === 'live' && (
        <button className="ghost" onClick={onStep}>
          Advance delivery step (demo)
        </button>
      )}

      <div className="actions">
        <a className="btn btn--outline" href="tel:+237675221100">
          <Icon name="phone" size={17} /> Call Rider
        </a>
        <a className="btn btn--outline" href="https://wa.me/237675221100">
          <Icon name="chat" size={17} /> WhatsApp Rider
        </a>
      </div>
    </div>
  )
}
