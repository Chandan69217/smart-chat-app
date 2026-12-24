import http from 'http';

import { env } from './config/env';
import { createApp } from './app';
import { attachChatSocket } from './sockets/chatSocket';
import { setSocketServer } from './lib/socketHub';

const app = createApp();
const server = http.createServer(app);

const io = attachChatSocket(server, env.CORS_ORIGIN);
setSocketServer(io);

server.listen(env.PORT, () => {
  console.log(`🚀 Candy Messenger API running on http://localhost:${env.PORT}`);
  console.log(`📡 Socket.IO listening on ws://localhost:${env.PORT}`);
});
