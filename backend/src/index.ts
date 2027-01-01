import fs from 'node:fs';
import path from 'node:path';
import cors from 'cors';
import express from 'express';
import { config } from './config';
import { initDatabase } from './db/database';
import { errorHandler, notFoundHandler } from './middleware/error';
import adminRouter from './routes/admin';
import authRouter from './routes/auth';
import discoverRouter from './routes/discover';
import libraryRouter from './routes/library';
import radioRouter from './routes/radio';
import searchRouter from './routes/search';
import settingsRouter from './routes/settings';
import songsRouter from './routes/songs';
import spotifyRouter from './routes/spotify';
import youtubePlayerRouter from './routes/youtubePlayer';
import { seedDatabase } from './services/seed';

export function createApp() {
  const app = express();
  app.use(cors());
  app.use(express.json({ limit: '5mb' }));
  app.use(express.urlencoded({ extended: true }));

  // Serve uploaded audio and artwork safely (multer generates UUID filenames)
  app.use('/uploads', express.static(config.uploadDir, { fallthrough: true }));

  app.get('/health', (_req, res) => {
    res.json({
      status: 'ok',
      appName: config.appName,
      version: '1.0.0',
      database: config.isPostgresConfigured ? 'postgres-configured' : 'sqlite-local',
      timestamp: new Date().toISOString(),
    });
  });

  app.use('/api/auth', authRouter);
  app.use('/api/discover', discoverRouter);
  app.use('/api/search', searchRouter);
  app.use('/api/songs', songsRouter);
  app.use('/api/library', libraryRouter);
  app.use('/api/radio', radioRouter);
  app.use('/api/settings', settingsRouter);
  app.use('/api/spotify', spotifyRouter);
  app.use('/api/youtube', youtubePlayerRouter);
  app.use('/api/admin', adminRouter);

  // Serve built Flutter Web app directly at "/" when available
  const flutterWebDir = path.resolve(__dirname, '../../app/build/web');
  const flutterIndex = path.join(flutterWebDir, 'index.html');
  if (fs.existsSync(flutterIndex)) {
    app.use(express.static(flutterWebDir));
    app.get(/^\/(?!api\/|uploads\/|health$).*/, (_req, res) => {
      res.sendFile(flutterIndex);
    });
  } else {
    app.get('/', (_req, res) => {
      res.json({
        appName: config.appName,
        status: 'ok',
        message: `${config.appName} API server is running.`,
        endpoints: {
          health: '/health',
          home: '/api/discover/home',
          search: '/api/search?q=Butta+Bomma',
          providers: '/api/discover/providers',
          explore: '/api/discover/explore',
          library: '/api/library',
        },
      });
    });
  }

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}

if (require.main === module) {
  initDatabase();
  seedDatabase();
  const app = createApp();
  app.listen(config.port, config.host, () => {
    console.log(`\n🎵 ${config.appName} API Server running at ${config.publicBaseUrl}`);
    console.log(`   SQLite DB : ${config.sqliteDbPath}`);
    console.log(`   Uploads   : ${config.uploadDir}`);
    console.log(`   Owner User: ${config.ownerUsername}`);
  });
}
