import { useState } from 'react'
import Icon from '../components/Icon'
import { GAS_BRANDS, GAS_SIZES, NEW_CYLINDER_EXTRA, xaf } from '../data'
import type { CartLine } from '../types'

type Props = {
  onBack: () => void
  onAdd: (lines: CartLine[], pickup: string) => void
}

type Service = 'swap' | 'new'

export default function GasScreen({ onBack, onAdd }: Props) {
  const [brandId, setBrandId] = useState('tradex')
  const [sizeId, setSizeId] = useState('12.5')
  const [service, setService] = useState<Service>('swap')

  const brand = GAS_BRANDS.find((b) => b.id === brandId) ?? GAS_BRANDS[0]
  const size = GAS_SIZES.find((s) => s.id === sizeId) ?? GAS_SIZES[1]
  const price = size.price + (service === 'new' ? NEW_CYLINDER_EXTRA : 0)

  function addToOrder() {
    onAdd(
      [
        {
          id: `gas-${brand.id}-${size.id}-${service}`,
          name: `${size.label} ${brand.name} ${service === 'swap' ? 'Gas Swap' : 'New Cylinder + Gas'}`,
          price,
          qty: 1,
        },
      ],
      `${brand.name} Depot, Half Mile`,
    )
  }

  return (
    <>
      <div className="body form">
        <div className="formhead">
          <button className="iconbtn iconbtn--plain" onClick={onBack} aria-label="Go back">
            <Icon name="back" size={20} />
          </button>
          <div>
            <h1 className="formhead__title">Cooking Gas Refill & Swap</h1>
            <p className="formhead__sub">Same-brand cylinder swap or new cylinder + gas</p>
          </div>
        </div>

        <section className="field">
          <h2 className="field__label">Select your brand</h2>
          <div className="brands">
            {GAS_BRANDS.map((b) => (
              <button
                key={b.id}
                className={`brand ${brandId === b.id ? 'is-active' : ''}`}
                onClick={() => setBrandId(b.id)}
              >
                <img className="brand__cyl" src={b.img} alt="" />
                <span className="brand__name">{b.name}</span>
              </button>
            ))}
          </div>
        </section>

        <section className="field">
          <h2 className="field__label">Size</h2>
          <div className="sizes">
            {GAS_SIZES.map((s) => (
              <button
                key={s.id}
                className={`size ${sizeId === s.id ? 'is-active' : ''}`}
                onClick={() => setSizeId(s.id)}
              >
                <span className="size__label">
                  {s.label} <span className="muted">({s.note})</span>
                </span>
                <span className="size__price">· {xaf(s.price)}</span>
              </button>
            ))}
          </div>
        </section>

        <section className="field">
          <h2 className="field__label">Service options</h2>
          <div className="options">
            <button
              className={`option ${service === 'swap' ? 'is-active' : ''}`}
              onClick={() => setService('swap')}
            >
              <span className="radio" />
              <span>
                Empty Cylinder Swap (Refill)
                <span className="option__sub">The rider collects your empty cylinder</span>
              </span>
            </button>
            <button
              className={`option ${service === 'new' ? 'is-active' : ''}`}
              onClick={() => setService('new')}
            >
              <span className="radio" />
              <span>
                New Cylinder + Gas <span className="muted">(+{xaf(NEW_CYLINDER_EXTRA)})</span>
                <span className="option__sub">Full cylinder delivered, yours to keep</span>
              </span>
            </button>
          </div>
        </section>
      </div>

      <div className="dock">
        <button className="btn" onClick={addToOrder}>
          Add Gas to Order · {xaf(price)}
        </button>
      </div>
    </>
  )
}
