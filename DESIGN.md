# Modern Mobile Messenger — Candy Design System (`DESIGN.md`)

> Single unified design system extracted from the **Modern Mobile Messenger** Google Stitch project (`projects/12444597301145267099` → **Candy**, `assets/1685692415591871487`).

## Aesthetic — "Joyful Pop"
Playful, bold, and energetic. Saturated accents, full pill shapes, glossy gradients, frosted glassmorphism bars, and tinted shadows.

---

## 1. Color Palette (`ThemeMode.system` — Light & Dark)

### Selectable Candy Accent Themes
Users pick an accent color during Onboarding (**Make it Yours**) or anytime in **Settings → Appearance**, which updates the entire app immediately in both light and dark modes:

| Accent | Light Primary | Dark Primary | Secondary (Light / Dark) |
|---|---|---|---|
| **Neon Pink** *(default)* | `#E040A0` | `#FF6EC4` | `#7C52AA` / `#B794F4` |
| **Sky Breeze** | `#0096CC` | `#4FD1FF` | `#5B63D3` / `#9EA6FF` |
| **Magic Violet** | `#7C52AA` | `#C39CFF` | `#E040A0` / `#FF72C6` |

### Core Surfaces

| Token | Light | Dark | Role |
|---|---|---|---|
| `background` | `#FEF7FF` | `#130D16` | Main canvas |
| `chatCanvas` | `#FFF9FC` | `#100B13` | Chat thread background |
| `surface` | `#FEF7FF` | `#17101B` | Primary surface |
| `surfaceContainerLowest` | `#FFFFFF` | `#1F1624` | Cards, inputs, incoming bubbles, glass bars |
| `surfaceContainerLow` | `#FBF2FB` | `#241A2A` | OTP inputs, phone pill fill, section headers |
| `surfaceContainer` | `#F8EEF8` | `#2A1F31` | Subtle container surface |
| `surfaceContainerHigh` | `#F2E8F2` | `#33263B` | Info pills |
| `surfaceContainerHighest` | `#ECE2EC` | `#3E2F47` | Elevated surface |
| `onSurface` | `#2E1A28` | `#F6ECF8` | Primary text |
| `onSurfaceVariant` | `#604868` | `#C3B0CB` | Secondary text |
| `outline` | `#907898` | `#8B7794` | Secondary outline |
| `outlineVariant` | `#DCC8E0` | `#473752` | Inactive dots, borders, dividers |
| `error` | `#E53E3E` | `#FF6B6B` | Error / destructive |
| `errorContainer` | `#FFE8E8` | `#4D1C22` | Error container fill |
| `online` | `#22C55E` | `#4ADE80` | Online presence indicator |
| `away` | `#F59E0B` | `#FBBF24` | Away presence indicator |
| `busy` | `#E53E3E` | `#FF6B6B` | Busy presence indicator |
| `offline` | `#A89EB0` | `#7D7085` | Offline presence indicator |

---

## 2. Typography (`DM Sans`)

| Style | Size | Weight | Line Height | Usage |
|---|---|---|---|---|
| `displaySmall` | `36px` | `800` | `1.12` | Onboarding & Auth hero headlines |
| `headlineLarge` | `30px` | `800` | `1.20` | Profile name, major titles |
| `headlineMedium` | `22px` | `800` | `28px` | App bar titles, section headers |
| `bodyLarge` | `17px` | `500` | `24px` | Contact names, large body text |
| `bodyMedium` | `16px` | `500` | `22px` | Message bubbles, previews, bio |
| `labelMedium` | `14px` | `700` | `20px` | Sender names, subtitles, chips |
| `labelSmall` | `11px` | `700` | `16px` | Bottom nav labels, timestamps, section tags |

---

## 3. Spacing, Radii & Elevation

- **Base grid**: `4px` (`marginMain: 20px`, `stackSm: 12px`, `stackMd: 24px`)
- **TopAppBar**: `64px` frosted glass (`BackdropFilter`, `sigma: 20`)
- **BottomNavBar**: `76px` frosted glass with pill-highlighted active tab
- **Radii**: Full pill (`9999px`) on buttons, search bars, inputs, badges, and avatars; `20px–24px` on message bubbles and cards; `36px–42px` on onboarding/auth containers
- **Shadows**: Tinted pink glow (`rgba(224, 64, 160, 0.25)`) & soft purple glow (`rgba(124, 82, 170, 0.16)`)

---

## 4. App Routes

- `/onboarding` — 5-slide onboarding (`Welcome`, `Instant Expressions`, `Secure & Private`, `Make it Yours`, `Stay in the Loop`)
- `/login` — Mobile phone login with country code picker
- `/verify-otp` — Responsive 6-digit OTP verification with countdown timer
- `/setup-profile` — Avatar, Display Name, and Bio setup
- `/chats` — Chats inbox (filter chips, archived row, pinned/muted/unread badges, long-press actions, New Chat/Group sheet)
- `/chats/:chatId` — Full chat thread (Audio/Video call triggers, in-chat search, Reply, Emoji/Stickers/GIFs picker, Reactions, Voice Notes, Photo/Video/Doc/Location/Contact/Poll/Event sharing, Pin Message banner, Disappearing timer, Edit/Star/Forward/Delete, Wallpaper, Block banner)
- `/starred` & `/broadcast` — All Starred Messages hub & Multi-recipient Broadcast announcements
- `/status` & `/status/:contactId` — 24h Status updates, text/photo creator, full-screen viewer with progress bars, like/reply & **Channels** (Follow/Unfollow)
- `/calls` & `/call/:contactId?video=true|false` — **Create Call Link**, Call history & full-screen Audio/Video calling UI with live timer and controls
- `/contacts` & `/contacts/:contactId` — Directory with Add Contact sheet, Pinned favorites, Profile view, Block/Unblock & Report
- `/settings` — Appearance (`System`/`Light`/`Dark` + Accent Color) & Account Settings hub
- `/settings/profile`, `/settings/privacy`, `/settings/notifications`, `/settings/storage`, `/settings/security`, `/settings/linked-devices`, `/settings/qr`, `/settings/wallpaper` — Full interactive settings suite
- `/feedback` — Candy feedback banners, badges, and interactive toasts
