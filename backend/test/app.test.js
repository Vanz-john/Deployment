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
        getUser: async (token) => ['student-token', 'admin-token'].includes(token)
          ? {
            data: {
              user: { id: token === 'admin-token' ? 'admin-1' : 'student-1' },
            },
            error: null,
          }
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
        if (table !== 'profiles') throw new Error(`Unexpected table: ${table}`);
        const profile = table === 'profiles' ? {
          select() { return this; },
          eq(_column, id) {
            this.userId = id;
            return this;
          },
          single: async function () {
            const isAdmin = this.userId === 'admin-1';
            return {
              data: {
                id: this.userId,
                name: isAdmin ? 'Test Admin' : 'Test Student',
                email: isAdmin ? 'admin@example.com' : 'student@example.com',
                role: isAdmin ? 'admin' : 'student',
                student_id: null,
              },
              error: null,
            };
          },
        } : null;
        return profile;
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

test('student accounts cannot create or modify shared content', async () => {
  const requests = [
    request(app).post('/api/v1/announcements').send({}),
    request(app).put('/api/v1/announcements/1').send({}),
    request(app).delete('/api/v1/announcements/1'),
    request(app).post('/api/v1/events').send({}),
    request(app).put('/api/v1/events/1').send({}),
    request(app).delete('/api/v1/events/1'),
    request(app).get('/api/v1/admin/notifications'),
    request(app).post('/api/v1/admin/notifications').send({}),
    request(app).put('/api/v1/admin/notifications/broadcast-1').send({}),
    request(app).delete('/api/v1/admin/notifications/broadcast-1'),
    request(app).delete('/api/v1/notifications/1'),
  ];
  const responses = await Promise.all(
    requests.map((requestPromise) =>
      requestPromise.set('Authorization', 'Bearer student-token')),
  );
  assert.deepEqual(responses.map((response) => response.status), Array(11).fill(403));
});
