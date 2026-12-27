import fs from 'fs';
import path from 'path';
import { env } from '../config/env';

/**
 * Abstract storage backend so local disk can be swapped for S3-compatible
 * object storage in Phase 6 without touching routes or models.
 */
export interface StorageProvider {
  put(key: string, buffer: Buffer): Promise<void>;
  getStream(key: string): fs.ReadStream;
  exists(key: string): Promise<boolean>;
  remove(key: string): Promise<void>;
}

export class LocalDiskStorage implements StorageProvider {
  private readonly rootDir: string;

  constructor(rootDir: string) {
    this.rootDir = path.resolve(rootDir);
    fs.mkdirSync(this.rootDir, { recursive: true });
  }

  private resolveSafePath(key: string): string {
    const cleaned = path.basename(key);
    if (!cleaned || cleaned !== key.replace(/^.*[\\/]/, '')) {
      throw new Error('Invalid storage key');
    }
    const target = path.resolve(this.rootDir, cleaned);
    if (!target.startsWith(this.rootDir + path.sep)) {
      throw new Error('Path traversal blocked');
    }
    return target;
  }

  async put(key: string, buffer: Buffer): Promise<void> {
    const filePath = this.resolveSafePath(key);
    await fs.promises.writeFile(filePath, buffer);
  }

  getStream(key: string): fs.ReadStream {
    return fs.createReadStream(this.resolveSafePath(key));
  }

  async exists(key: string): Promise<boolean> {
    try {
      await fs.promises.access(this.resolveSafePath(key), fs.constants.R_OK);
      return true;
    } catch {
      return false;
    }
  }

  async remove(key: string): Promise<void> {
    try {
      await fs.promises.unlink(this.resolveSafePath(key));
    } catch {
      // Ignore missing files during cleanup.
    }
  }
}

export const storageService: StorageProvider = new LocalDiskStorage(env.UPLOAD_DIR);
