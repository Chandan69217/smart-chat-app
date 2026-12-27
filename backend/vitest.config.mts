import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'node',
    include: ['tests/**/*.test.ts'],
    clearMocks: true,
    env: {
      NODE_ENV: 'test',
      JWT_SECRET: 'test-jwt-secret-key-must-be-at-least-32-chars-long!',
      DATABASE_URL: 'mysql://test:test@localhost:3306/candy_test',
      DEV_RETURN_OTP: 'false',
      UPLOAD_DIR: './tmp-test-uploads',
    },
  },
});
