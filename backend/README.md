# Candy Messenger Backend

Node.js + Express.js + Prisma (MySQL) + TypeScript + Socket.IO backend for the Candy Messenger Flutter app.

## Quick Setup

```bash
cd backend
cp .env.example .env
# Edit .env with your MySQL DATABASE_URL and a strong JWT_SECRET

npm install
npm run prisma:generate
npm run prisma:push      # or: npm run prisma:migrate
npm run prisma:seed      # seeds demo user +12345677890, contacts, chats, poll, event, calls, statuses & channels
npm run dev
```

## API Endpoints

- **Health**: `GET /health`
- **Auth**: `POST /api/auth/request-otp`, `POST /api/auth/verify-otp`, `GET /api/auth/me`, `PATCH /api/auth/me`
- **Contacts**: `GET /api/contacts`, `POST /api/contacts`, `GET /api/contacts/:id`, `POST /api/contacts/:id/block`, `DELETE /api/contacts/:id/block`
- **Chats**: `GET /api/chats`, `GET /api/chats/starred`, `POST /api/chats/direct`, `POST /api/chats/group`, `POST /api/chats/broadcast`, `PATCH /api/chats/:id/flags`, `POST /api/chats/:id/read`, `DELETE /api/chats/:id`
- **Messages**: `GET /api/chats/:id/messages`, `POST /api/chats/:id/messages`, `PATCH /api/chats/:id/messages/:messageId`, `DELETE /api/chats/:id/messages/:messageId`, `POST .../reactions`, `POST .../star`, `POST .../vote`, `POST .../rsvp`, `POST .../forward`
- **Calls**: `GET /api/calls`, `POST /api/calls`, `POST /api/calls/link`, `DELETE /api/calls`
- **Status**: `GET /api/status`, `POST /api/status`, `POST /api/status/:id/view`, `POST /api/status/:id/like`, `DELETE /api/status/:id`
- **Channels**: `GET /api/channels`, `POST /api/channels/:id/follow`
- **Settings**: `GET /api/settings`, `PATCH /api/settings`, `POST /api/settings/devices`, `DELETE /api/settings/devices/:id`

## Socket.IO Events

Authenticate handshake with `{ auth: { token: "<jwt>" } }`:
- `thread:join`, `thread:leave`
- `typing:start`, `typing:stop` → broadcasts `typing:update`
- Server broadcasts `message:new`, `message:updated`, `message:deleted`, `message:reactions`
- WebRTC signaling pass-through: `call:offer`, `call:answer`, `call:ice`
