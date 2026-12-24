import { Request, Response, NextFunction } from 'express';
import { verifyAccessToken } from '../lib/jwt';
import { AppError } from '../utils/appError';

export interface AuthRequest extends Request {
  userId?: string;
  userPhone?: string;
}

export function requireAuth(req: AuthRequest, _res: Response, next: NextFunction): void {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    next(new AppError(401, 'Missing or invalid Authorization header', 'UNAUTHORIZED'));
    return;
  }

  const token = header.slice(7).trim();
  if (!token) {
    next(new AppError(401, 'Empty Bearer token', 'UNAUTHORIZED'));
    return;
  }

  try {
    const decoded = verifyAccessToken(token);
    req.userId = decoded.userId;
    req.userPhone = decoded.phone;
    next();
  } catch {
    next(new AppError(401, 'Invalid or expired access token', 'INVALID_TOKEN'));
  }
}
