import Icon from '../components/Icon'
import { orderState, xaf, zoneById } from '../data'
import type { Order } from '../types'

type Props = {
  orders: Order[]
  onOpen: (id: string) => void
  onCancel: (id: string) => void
  onReorder: (id: string) => void
  onHome: () => void
}

const when = (ts: number) =>
  new Date(ts).toLocaleString('en-US', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' })

const LABELS = { live: 'On the way', delivered: 'Delivered', cancelled: 'Cancelled' }

export default function OrdersScreen({ orders, onOpen, onCancel, onReorder, onHome }: Props) {
  if (orders.length === 0) {
    return (
      <div className="body pad">
        <div className="empty">
          <span className="empty__ico">
            <Icon name="orders" size={26} />
          </span>
          <h1>No orders yet</h1>
          <p className="muted">Your orders will show here after you place one.</p>
          <button className="btn" onClick={onHome}>
            Go to Home
          </button>
        </div>
      </div>
    )
  }

  return (
    <div className="body orders">
      <div className="status__head">
        <div className="status__headtext">
          <p className="muted">
            {orders.length} order{orders.length > 1 ? 's' : ''}
          </p>
          <h1 className="status__title">My Orders</h1>
        </div>
      </div>

      <div className="card list">
        {orders.map((order) => {
          const state = orderState(order)
          const live = state === 'live'
          return (
            <div key={order.id} className="order-row">
              <button className="order-row__open" onClick={() => onOpen(order.id)}>
                <span className="order-row__main">
                  <span className="order-row__title">
                    {order.kind} · #{order.id}
                  </span>
                  <span className="order-row__sub">
                    {when(order.placedAt)} · {zoneById(order.zoneId).name}
                  </span>
                </span>
                <span className="order-row__total">{xaf(order.total)}</span>
              </button>

              <div className="order-row__foot">
                <span className={`tag ${state === 'delivered' ? 'tag--done' : ''} ${state === 'cancelled' ? 'tag--off' : ''}`}>
                  {LABELS[state]}
                </span>
                {live ? (
                  <button className="order-row__action order-row__action--danger" onClick={() => onCancel(order.id)}>
                    Cancel order
                  </button>
                ) : (
                  <button className="order-row__action" onClick={() => onReorder(order.id)}>
                    Reorder
                  </button>
                )}
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}
