import crypto from 'crypto';
import { env } from '../config/env';

/** Cryptographically secure 6-digit OTP using Node `crypto.randomInt`. */
export function generateOtpCode(): string {
  return crypto.randomInt(100000, 1000000).toString();
}

/** HMAC-SHA256 hash of an OTP bound to the phone number and server secret. */
export function hashOtp(phone: string, code: string): string {
  return crypto
    .createHmac('sha256', env.JWT_SECRET)
    .update(`otp:${phone}:${code}`)
    .digest('hex');
}

export function verifyOtpHash(phone: string, code: string, storedHash: string): boolean {
  const candidate = Buffer.from(hashOtp(phone, code), 'hex');
  const expected = Buffer.from(storedHash, 'hex');
  if (candidate.length !== expected.length) return false;
  return crypto.timingSafeEqual(candidate, expected);
}

/** Per-user salted scrypt hash for chat lock PINs (never stored plaintext). */
export function hashPin(pin: string): string {
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(pin, salt, 32).toString('hex');
  return `${salt}:${derived}`;
}

export function verifyPinHash(pin: string, storedHash: string): boolean {
  const parts = storedHash.split(':');
  if (parts.length !== 2) return false;
  const [salt, expectedHex] = parts;
  const candidate = crypto.scryptSync(pin, salt, 32);
  const expected = Buffer.from(expectedHex, 'hex');
  if (candidate.length !== expected.length) return false;
  return crypto.timingSafeEqual(candidate, expected);
}
