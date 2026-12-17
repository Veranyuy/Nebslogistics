import { PAYMENTS, PAYMENT_IDS, ZONES, linesTotal, xaf, zoneById } from '../data'
import type { Draft, Payment } from '../types'

type Props = {
  draft: Draft
  zoneId: string
  onZone: (id: string) => void
  payment: Payment
  onPayment: (p: Payment) => void
  onPlace: () => void
}

export default function ReviewScreen({ draft, zoneId, onZone, payment, onPayment, onPlace }: Props) {
  const zone = zoneById(zoneId)
  const subtotal = linesTotal(draft.lines)

  return (
    <>
      <div className="body form">
        <div className="formhead">
          <div>
            <h1 className="formhead__title">Review order</h1>
            <p className="formhead__sub">{draft.kind} · collected by a bike rider</p>
          </div>
        </div>

        <div className="card pad">
          <p className="card__label">Order summary</p>
          {draft.lines.length === 0 ? (
            <div className="sumrow sumrow--muted">
              <span>No items</span>
              <span>Rider collects the parcel</span>
            </div>
          ) : (
            draft.lines.map((line) => (
              <div key={line.id} className="sumrow">
                <span>
                  {line.qty > 1 ? `${line.qty} × ` : ''}
                  {line.name}
                </span>
                <span>{xaf(line.price * line.qty)}</span>
              </div>
            ))
          )}
          {draft.note && (
            <div className="sumrow sumrow--muted">
              <span>Details</span>
              <span>{draft.note}</span>
            </div>
          )}
          <div className="sumrow sumrow--muted">
            <span>Pickup</span>
            <span>{draft.pickup}</span>
          </div>
        </div>

        <section className="field">
          <label className="field__label" htmlFor="zone">
            Delivery landmark
          </label>
          <select id="zone" className="input" value={zoneId} onChange={(e) => onZone(e.target.value)}>
            {ZONES.map((z) => (
              <option key={z.id} value={z.id}>
                {z.name} — {xaf(z.fee)} delivery
              </option>
            ))}
          </select>
        </section>

        <section className="field">
          <h2 className="field__label">Payment</h2>
          <div className="pay">
            {PAYMENT_IDS.map((id) => (
              <button
                key={id}
                className={`pay__item ${payment === id ? 'is-active' : ''}`}
                onClick={() => onPayment(id)}
              >
                {PAYMENTS[id]}
              </button>
            ))}
          </div>
          {payment === 'cash' && (
            <p className="hint">Rider collects cash on delivery. High-value cash orders need a phone confirmation.</p>
          )}
        </section>

        <div className="card pad totals">
          {draft.lines.length > 0 && (
            <div className="sumrow">
              <span>Items</span>
              <span>{xaf(subtotal)}</span>
            </div>
          )}
          <div className="sumrow">
            <span>Delivery to {zone.name}</span>
            <span>{xaf(zone.fee)}</span>
          </div>
          <div className="sumrow sumrow--total">
            <span>Total</span>
            <span>{xaf(subtotal + zone.fee)}</span>
          </div>
        </div>
      </div>

      <div className="dock">
        <button className="btn" onClick={onPlace}>
          Place Order · {xaf(subtotal + zone.fee)}
        </button>
      </div>
    </>
  )
}
