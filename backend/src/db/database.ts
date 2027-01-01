import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { config } from '../config';

let dbInstance: DatabaseSync | null = null;

export function getDb(): DatabaseSync {
  if (!dbInstance) {
    throw new Error('Database not initialized. Call initDatabase() first.');
  }
  return dbInstance;
}

export function initDatabase(customPath?: string): DatabaseSync {
  const dbPath = customPath || config.sqliteDbPath;
  if (dbPath !== ':memory:') {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  fs.mkdirSync(path.join(config.uploadDir, 'audio'), { recursive: true });
  fs.mkdirSync(path.join(config.uploadDir, 'artwork'), { recursive: true });

  const db = new DatabaseSync(dbPath);
  const candidates = [
    path.resolve(__dirname, 'schema.sql'),
    path.resolve(__dirname, '../../src/db/schema.sql'),
  ];
  const schemaPath = candidates.find((p) => fs.existsSync(p));
  if (!schemaPath) {
    throw new Error(`Could not locate schema.sql in: ${candidates.join(', ')}`);
  }
  const schemaSql = fs.readFileSync(schemaPath, 'utf-8');
  db.exec(schemaSql);
  // Safe additive migration for existing SQLite databases
  const cols = db.prepare(`PRAGMA table_info(songs)`).all() as Array<{ name: string }>;
  if (!cols.some((c) => c.name === 'quality_urls_json')) {
    db.exec(`ALTER TABLE songs ADD COLUMN quality_urls_json TEXT NOT NULL DEFAULT '{}'`);
  }
  dbInstance = db;
  return db;
}

export function closeDatabase(): void {
  if (dbInstance) {
    dbInstance.close();
    dbInstance = null;
  }
}

export function nowIso(): string {
  return new Date().toISOString();
}

export function parseJson<T>(raw: unknown, fallback: T): T {
  if (typeof raw !== 'string' || !raw.trim()) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}
