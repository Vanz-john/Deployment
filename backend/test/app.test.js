import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { createApp } from '../src/app.js';

let app;

before(() => {
  app = createApp({
    allowedOrigins: ['http://localhost:5000'],
    authClient: {
      auth: {
        getUser: async (token) => token === 'student-token'
          ? { data: { user: { id: 'student-1' } }, error: null }
          : { data: { user: null }, error: new Error('Invalid token') },
        signUp: async ({ options }) => {
          assert.equal(options.data.role, 'student');
          return {
            data: {
              user: { id: 'student-1' },
              session: { access_token: 'student-token' },
            },
            error: null,
          };
        },
      },
    },
    adminClient: {
      from(table) {
        assert.equal(table, 'profiles');
        return {
          select() { return this; },
          eq() { return this; },
          single: async () => ({
            data: {
              id: 'student-1',
              name: 'Test Student',
              email: 'student@example.com',
              role: 'student',
              student_id: null,
            },
            error: null,
          }),
        };
      },
    },
  });
});

test('health endpoint is available without a token', async () => {
  const response = await request(app).get('/api/v1/health');
  assert.equal(response.status, 200);
  assert.deepEqual(response.body, { status: 'ok' });
});

test('protected endpoints reject requests without a bearer token', async () => {
  const response = await request(app).get('/api/v1/announcements');
  assert.equal(response.status, 401);
  assert.equal(response.body.message, 'A valid access token is required.');
});

test('registration validates input before contacting Supabase', async () => {
  const response = await request(app)
    .post('/api/v1/auth/register')
    .send({ name: '', email: 'not-an-email', password: 'short', password_confirmation: 'different' });
  assert.equal(response.status, 422);
  assert.ok(response.body.errors.name);
  assert.ok(response.body.errors.email);
  assert.ok(response.body.errors.password_confirmation);
});

test('public registration cannot create an administrator account', async () => {
  const response = await request(app)
    .post('/api/v1/auth/register')
    .send({
      name: 'Test Student',
      email: 'student@example.com',
      password: 'password123',
      password_confirmation: 'password123',
      role: 'admin',
    });
  assert.equal(response.status, 201);
  assert.equal(response.body.data.user.role, 'student');
});

test('student accounts cannot access the admin student directory', async () => {
  const response = await request(app)
    .get('/api/v1/students')
    .set('Authorization', 'Bearer student-token');
  assert.equal(response.status, 403);
  assert.equal(response.body.message, 'Administrator access is required.');
});
