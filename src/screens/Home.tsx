import { useState } from 'react'
import Icon from '../components/Icon'
import { VENDORS } from '../data'

type Props = {
  onOpenVendor: (id: string) => void
  onOpenGas: () => void
  onOpenParcel: () => void
}

export default function Home({ onOpenVendor, onOpenGas, onOpenParcel }: Props) {
  const [query, setQuery] = useState('')
  const q = query.trim().toLowerCase()

  const vendors = q
    ? VENDORS.filter(
        (v) => v.name.toLowerCase().includes(q) || v.dishes.some((d) => d.name.toLowerCase().includes(q)),
      )
    : VENDORS.slice(0, 3)

  return (
    <div className="body home">
      <div className="home__top">
        <span className="pill pill--loc">
          <Icon name="pin" size={14} />
          Limbe · Half Mile
          <Icon name="down" size={14} />
        </span>

        <h1 className="hello">Hello!</h1>
        <p className="hello__sub">What are we delivering today?</p>

        <label className="search">
          <Icon name="search" size={18} />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search food, cooking gas, groceries..."
          />
        </label>
      </div>

      <div className="tiles">
        <button className="tile" onClick={() => onOpenVendor('half-mile')}>
          <span className="tile__ico tile__ico--food">
            <Icon name="food" size={22} />
          </span>
          <span className="tile__label">Food Delivery</span>
        </button>
        <button className="tile" onClick={onOpenGas}>
          <span className="tile__ico tile__ico--gas">
            <Icon name="gas" size={22} />
          </span>
          <span className="tile__label">Cooking Gas</span>
        </button>
        <button className="tile" onClick={() => onOpenVendor('bota-market')}>
          <span className="tile__ico tile__ico--shop">
            <Icon name="grocery" size={22} />
          </span>
          <span className="tile__label">Groceries & Shops</span>
        </button>
        <button className="tile" onClick={onOpenParcel}>
          <span className="tile__ico tile__ico--parcel">
            <Icon name="parcel" size={22} />
          </span>
          <span className="tile__label">Send a Parcel</span>
        </button>
      </div>

      <section className="section">
        <div className="section__head">
          <h2>{q ? 'Shops that match' : 'Popular in Limbe'}</h2>
        </div>

        <div className="hscroll">
          {vendors.map((vendor) => (
            <button key={vendor.id} className="vcard" onClick={() => onOpenVendor(vendor.id)}>
              <img className="vcard__cover" src={vendor.img} alt="" />
              <span className="vcard__name">{vendor.name}</span>
              <span className="vcard__meta">
                <Icon name="star" size={12} /> {vendor.rating} · {vendor.zone}
              </span>
              <span className="vcard__eta">25–35 min</span>
            </button>
          ))}
          {vendors.length === 0 && <p className="muted">No shop matches that search.</p>}
        </div>
      </section>
    </div>
  )
}
