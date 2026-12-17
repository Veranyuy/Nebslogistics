import Icon from './Icon'

type Tab = 'home' | 'orders' | 'rider'

type Props = {
  current: Tab
  onSelect: (tab: Tab) => void
}

const ITEMS = [
  { id: 'home', label: 'Home', icon: 'home' },
  { id: 'orders', label: 'Orders', icon: 'orders' },
  { id: 'rider', label: 'Rider', icon: 'rider' },
] as const

export default function Nav({ current, onSelect }: Props) {
  return (
    <nav className="nav">
      {ITEMS.map((item) => (
        <button
          key={item.id}
          className={`nav__item ${current === item.id ? 'is-active' : ''}`}
          onClick={() => onSelect(item.id)}
        >
          <Icon name={item.icon} size={22} />
          <span>{item.label}</span>
        </button>
      ))}
    </nav>
  )
}
