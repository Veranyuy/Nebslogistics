export type IconName =
  | 'search'
  | 'back'
  | 'down'
  | 'star'
  | 'plus'
  | 'phone'
  | 'chat'
  | 'home'
  | 'orders'
  | 'rider'
  | 'user'
  | 'pin'
  | 'store'
  | 'check'
  | 'food'
  | 'gas'
  | 'grocery'
  | 'parcel'

type Props = { name: IconName; size?: number }

export default function Icon({ name, size = 20 }: Props) {
  const common = {
    width: size,
    height: size,
    viewBox: '0 0 24 24',
    fill: 'none',
    stroke: 'currentColor',
    strokeWidth: 1.8,
    strokeLinecap: 'round' as const,
    strokeLinejoin: 'round' as const,
    'aria-hidden': true,
  }

  switch (name) {
    case 'search':
      return (
        <svg {...common}>
          <circle cx="11" cy="11" r="7" />
          <path d="M16.5 16.5 21 21" />
        </svg>
      )
    case 'back':
      return (
        <svg {...common}>
          <path d="M15 5 8 12l7 7" />
        </svg>
      )
    case 'down':
      return (
        <svg {...common}>
          <path d="M6 9l6 6 6-6" />
        </svg>
      )
    case 'star':
      return (
        <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden>
          <path d="M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1.1 5.9-5.3-2.9-5.3 2.9 1.1-5.9L3.5 9.7l5.9-.8z" />
        </svg>
      )
    case 'plus':
      return (
        <svg {...common}>
          <path d="M12 5v14M5 12h14" />
        </svg>
      )
    case 'phone':
      return (
        <svg {...common}>
          <path d="M6.6 3.5h3l1.5 4-2 1.4a12 12 0 0 0 5.6 5.6l1.4-2 4 1.5v3a2 2 0 0 1-2.1 2A16.5 16.5 0 0 1 4.5 5.6a2 2 0 0 1 2.1-2.1Z" />
        </svg>
      )
    case 'chat':
      return (
        <svg {...common}>
          <path d="M4 6.5A2.5 2.5 0 0 1 6.5 4h11A2.5 2.5 0 0 1 20 6.5v7a2.5 2.5 0 0 1-2.5 2.5H9l-5 3.5V6.5Z" />
          <path d="M8.5 10.5h7M8.5 13h4" />
        </svg>
      )
    case 'home':
      return (
        <svg {...common}>
          <path d="M4 10.6 12 4l8 6.6V20h-5.5v-5h-5v5H4Z" />
        </svg>
      )
    case 'orders':
      return (
        <svg {...common}>
          <rect x="5" y="3.5" width="14" height="17" rx="2.5" />
          <path d="M9 8.5h6M9 12h6M9 15.5h4" />
        </svg>
      )
    case 'rider':
      return (
        <svg {...common}>
          <circle cx="6" cy="17" r="2.8" />
          <circle cx="18" cy="17" r="2.8" />
          <path d="M6 17l4.5-6.5H15l3 6.5M10.5 10.5 8.8 6.5H6.2" />
        </svg>
      )
    case 'user':
      return (
        <svg {...common}>
          <circle cx="12" cy="8.2" r="3.6" />
          <path d="M5 20c1.4-3.9 4-5.2 7-5.2s5.6 1.3 7 5.2" />
        </svg>
      )
    case 'pin':
      return (
        <svg {...common}>
          <path d="M12 21s6-5.4 6-10a6 6 0 1 0-12 0c0 4.6 6 10 6 10Z" />
          <circle cx="12" cy="11" r="2.2" />
        </svg>
      )
    case 'store':
      return (
        <svg {...common}>
          <path d="M4 9.5h16V20H4z" />
          <path d="M3 9.5 4.8 5h14.4L21 9.5M9.5 20v-5.5h5V20" />
        </svg>
      )
    case 'check':
      return (
        <svg {...common}>
          <path d="M5 12.5 10 17.5 19 7" />
        </svg>
      )
    case 'food':
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="7.5" />
          <circle cx="12" cy="12" r="3.6" />
        </svg>
      )
    case 'gas':
      return (
        <svg {...common}>
          <rect x="7.5" y="7" width="9" height="13" rx="2.2" />
          <path d="M10 7V4h4v3M9 11h6" />
        </svg>
      )
    case 'grocery':
      return (
        <svg {...common}>
          <path d="M6 8h12l-1.1 12H7.1L6 8Z" />
          <path d="M9.5 8V6.2a2.5 2.5 0 0 1 5 0V8" />
        </svg>
      )
    case 'parcel':
      return (
        <svg {...common}>
          <path d="M12 3.5 20 8v8.5L12 21l-8-4.5V8z" />
          <path d="M4 8l8 4.5L20 8M12 12.5V21" />
        </svg>
      )
    default:
      return null
  }
}
