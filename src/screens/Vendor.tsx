import { useState } from 'react'
import Icon from '../components/Icon'
import { xaf } from '../data'
import type { Dish, Vendor } from '../data'
import type { CartLine } from '../types'

type Props = {
  vendor: Vendor
  onBack: () => void
  onAdd: (line: CartLine) => void
}

export default function VendorScreen({ vendor, onBack, onAdd }: Props) {
  const categories = ['All Items', ...Array.from(new Set(vendor.dishes.map((d) => d.category)))]
  const [category, setCategory] = useState('All Items')

  const dishes = category === 'All Items' ? vendor.dishes : vendor.dishes.filter((d) => d.category === category)

  function add(dish: Dish) {
    onAdd({ id: `${vendor.id}-${dish.id}`, name: dish.name, price: dish.price, qty: 1 })
  }

  return (
    <div className="body vendor">
      <div className="cover">
        <button className="cover__back" onClick={onBack} aria-label="Go back">
          <Icon name="back" size={20} />
        </button>
        <img className="cover__img" src={vendor.img} alt="" />
        <span className="cover__badge">25–35 min</span>
      </div>

      <div className="sheet">
        <h1 className="vendor__name">{vendor.name}</h1>
        <p className="vendor__meta">
          <span className="rating">
            <Icon name="star" size={13} /> {vendor.rating}
          </span>
          <span className="muted">({vendor.orders})</span>
          <span className="muted">· {vendor.zone}</span>
        </p>

        <div className="chips">
          {categories.map((c) => (
            <button
              key={c}
              className={`chip ${category === c ? 'is-active' : ''}`}
              onClick={() => setCategory(c)}
            >
              {c}
            </button>
          ))}
        </div>

        <div className="card list">
          {dishes.map((dish) => (
            <div key={dish.id} className="dish">
              <img className="dish__img" src={dish.img} alt="" />
              <div className="dish__main">
                <p className="dish__name">{dish.name}</p>
                <p className="dish__price">{xaf(dish.price)}</p>
              </div>
              <button className="addbtn" onClick={() => add(dish)} aria-label={`Add ${dish.name}`}>
                <Icon name="plus" size={17} />
              </button>
            </div>
          ))}
          {dishes.length === 0 && <p className="muted pad">Nothing in this category yet.</p>}
        </div>

        <p className="note">
          <Icon name="store" size={15} /> {vendor.name} does not use a tablet. The rider calls ahead and buys at the
          counter.
        </p>
      </div>
    </div>
  )
}
