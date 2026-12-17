import { useState } from 'react'
import Icon from '../components/Icon'
import { ZONES, xaf } from '../data'

type Props = {
  onBack: () => void
  onRequest: (pickup: string, note: string, zoneId: string) => void
}

const PACKAGES = ['Box / Documents / Personal Item', 'Food pack', 'Cylinder (swap)', 'Fragile item', 'Other']

export default function ParcelScreen({ onBack, onRequest }: Props) {
  const [pickup, setPickup] = useState('Down Beach, near Mimaror')
  const [dropoff, setDropoff] = useState('mile-4')
  const [pkg, setPkg] = useState(PACKAGES[0])
  const [receiver, setReceiver] = useState('Amadou (+237 675 22 11 00)')

  const zone = ZONES.find((z) => z.id === dropoff) ?? ZONES[0]

  return (
    <>
      <div className="body form">
        <div className="formhead">
          <button className="iconbtn iconbtn--plain" onClick={onBack} aria-label="Go back">
            <Icon name="back" size={20} />
          </button>
          <div>
            <h1 className="formhead__title">Send a Parcel / Errand</h1>
            <p className="formhead__sub">A rider collects and delivers across Limbe</p>
          </div>
        </div>

        <section className="field">
          <label className="field__label" htmlFor="pickup">
            <span className="dot dot--green" /> Pickup
          </label>
          <input id="pickup" className="input" value={pickup} onChange={(e) => setPickup(e.target.value)} />
        </section>

        <section className="field">
          <label className="field__label" htmlFor="dropoff">
            <span className="dot dot--red" /> Drop-off
          </label>
          <select id="dropoff" className="input" value={dropoff} onChange={(e) => setDropoff(e.target.value)}>
            {ZONES.map((z) => (
              <option key={z.id} value={z.id}>
                {z.name} — {xaf(z.fee)} delivery
              </option>
            ))}
          </select>
        </section>

        <section className="field">
          <label className="field__label" htmlFor="package">
            Package details
          </label>
          <select id="package" className="input" value={pkg} onChange={(e) => setPkg(e.target.value)}>
            {PACKAGES.map((p) => (
              <option key={p} value={p}>
                {p}
              </option>
            ))}
          </select>
        </section>

        <section className="field">
          <label className="field__label" htmlFor="receiver">
            Receiver
          </label>
          <input id="receiver" className="input" value={receiver} onChange={(e) => setReceiver(e.target.value)} />
        </section>
      </div>

      <div className="dock">
        <div className="dock__row">
          <span className="muted">Estimated delivery fee</span>
          <strong>{xaf(zone.fee)}</strong>
        </div>
        <button className="btn" onClick={() => onRequest(pickup, `${pkg} · ${receiver}`, dropoff)}>
          Continue
        </button>
      </div>
    </>
  )
}
