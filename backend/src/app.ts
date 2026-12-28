import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import morgan from 'morgan';
import rateLimit from 'express-rate-limit';

import { env } from './config/env';
import { errorHandler } from './middleware/errorHandler';
import { authRouter } from './routes/auth.routes';
import { contactsRouter } from './routes/contacts.routes';
import { chatsRouter } from './routes/chats.routes';
import { callsRouter } from './routes/calls.routes';
import { statusRouter } from './routes/status.routes';
import { channelsRouter } from './routes/channels.routes';
import { settingsRouter } from './routes/settings.routes';
import { notificationsRouter } from './routes/notifications.routes';
import { uploadsRouter } from './routes/uploads.routes';
import { devicesRouter } from './routes/devices.routes';

export function createApp() {
  const app = express();

  app.set('trust proxy', 1);

  app.use(helmet());
  app.use(
    cors({
      origin: env.CORS_ORIGIN === '*' ? true : env.CORS_ORIGIN.split(','),
      credentials: true,
    }),
  );
  app.use(express.json({ limit: '5mb' }));
  app.use(morgan(env.NODE_ENV === 'production' ? 'combined' : 'dev'));
  app.use(
    '/api',
    rateLimit({
      windowMs: 60 * 1000,
      max: 240,
      standardHeaders: true,
      legacyHeaders: false,
    }),
  );

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', service: 'candy-messenger-backend', timestamp: new Date().toISOString() });
  });

  app.use('/api/auth', authRouter);
  app.use('/api/contacts', contactsRouter);
  app.use('/api/chats', chatsRouter);
  app.use('/api/calls', callsRouter);
  app.use('/api/status', statusRouter);
  app.use('/api/channels', channelsRouter);
  app.use('/api/settings', settingsRouter);
  app.use('/api/notifications', notificationsRouter);
  app.use('/api/uploads', uploadsRouter);
  app.use('/api/devices', devicesRouter);

  app.use((_req, res) => {
    res.status(404).json({ success: false, error: 'NOT_FOUND', message: 'Endpoint not found' });
  });

  app.use(errorHandler);
  return app;
}
