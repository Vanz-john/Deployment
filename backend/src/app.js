import cors from 'cors';
import { randomUUID } from 'node:crypto';
import express from 'express';
import rateLimit from 'express-rate-limit';
import helmet from 'helmet';
import { z } from 'zod';

class ApiError extends Error {
  constructor(status, message, errors) {
    super(message);
    this.status = status;
    this.errors = errors;
  }
}

const profileFields = 'id,name,email,role,student_id';
const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const announcementFields = 'id,title,body,category,priority,is_pinned,expires_at,created_at';
const eventFields = 'id,title,description,location,date,time_start,category,capacity,is_free,event_rsvps(count)';
const notificationFields = 'id,title,message,type,is_read,read_at,created_at';

function asyncRoute(handler) {
  return (req, res, next) => Promise.resolve(handler(req, res, next)).catch(next);
}

function validationErrors(error) {
  return Object.fromEntries(
    error.issues.map((issue) => [
      issue.path.join('_'),
      [issue.message],
    ]),
  );
}

function parse(schema, value) {
  const result = schema.safeParse(value);
  if (!result.success) {
    throw new ApiError(422, 'The submitted data is invalid.', validationErrors(result.error));
  }
  return result.data;
}

function getErrorMessage(error) {
  return error?.message || 'The request could not be completed.';
}

async function loadProfile(adminClient, userId) {
  const { data, error } = await adminClient
    .from('profiles')
    .select(profileFields)
    .eq('id', userId)
    .single();
  if (error) throw error;
  return data;
}

function requireAdmin(req, res, next) {
  if (req.profile.role !== 'admin') {
    return next(new ApiError(403, 'Administrator access is required.'));
  }
  return next();
}

function eventDto(row) {
  const count = row.event_rsvps?.[0]?.count ?? 0;
  const { event_rsvps: _rsvps, ...event } = row;
  return {
    ...event,
    rsvp_count: count,
    seats_available: Math.max(0, event.capacity - count),
    is_full: count >= event.capacity,
  };
}

function currentAcademicYear() {
  const now = new Date();
  const startYear = now.getMonth() >= 7 ? now.getFullYear() : now.getFullYear() - 1;
  return `${startYear}-${startYear + 1}`;
}

export function createApp({ authClient, adminClient, allowedOrigins } = {}) {
  if (!authClient || !adminClient) {
    throw new Error('Supabase authClient and adminClient are required.');
  }

  const app = express();
  const origins = allowedOrigins
    ?? (process.env.CORS_ORIGINS || 'http://localhost:3000,http://localhost:5000')
      .split(',')
      .map((origin) => origin.trim())
      .filter(Boolean);

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(cors({
    origin(origin, callback) {
      if (
        !origin
        || origins.includes(origin)
        || /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)
      ) return callback(null, true);
      return callback(new ApiError(403, 'This origin is not allowed.'));
    },
  }));
  app.use(express.json({ limit: '1mb' }));

  const router = express.Router();
  router.use(rateLimit({ windowMs: 15 * 60 * 1000, limit: 300, standardHeaders: true, legacyHeaders: false }));
  router.get('/health', (_req, res) => res.json({ status: 'ok' }));

  const authLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    limit: 20,
    standardHeaders: true,
    legacyHeaders: false,
  });

  router.post('/auth/register', authLimiter, asyncRoute(async (req, res) => {
    const body = parse(z.object({
      name: z.string().trim().min(1).max(120),
      email: z.string().trim().email().max(254),
      password: z.string().min(8).max(128),
      password_confirmation: z.string(),
      student_id: z.string().trim().max(80).optional(),
    }).refine((value) => value.password === value.password_confirmation, {
      path: ['password_confirmation'],
      message: 'Passwords do not match.',
    }), req.body);

    const { data, error } = await authClient.auth.signUp({
      email: body.email.toLowerCase(),
      password: body.password,
      options: {
        data: {
          name: body.name,
          student_id: body.student_id || null,
          role: 'student',
        },
      },
    });
    if (error) {
      const duplicate = /already|registered/i.test(error.message);
      throw new ApiError(duplicate ? 409 : 400, duplicate ? 'An account with this email already exists.' : error.message);
    }
    if (!data.session) {
      throw new ApiError(
        409,
        'Your account was created. Confirm your email, then sign in. For instant sign-in, disable email confirmation in Supabase Auth.',
      );
    }

    const profile = await loadProfile(adminClient, data.user.id);
    res.status(201).json({
      data: { token: data.session.access_token, user: profile },
    });
  }));

  router.post('/auth/login', authLimiter, asyncRoute(async (req, res) => {
    const body = parse(z.object({
      email: z.string().trim().email(),
      password: z.string().min(1),
    }), req.body);
    const { data, error } = await authClient.auth.signInWithPassword({
      email: body.email.toLowerCase(),
      password: body.password,
    });
    if (error || !data.session) {
      throw new ApiError(401, 'Invalid email or password.');
    }
    const profile = await loadProfile(adminClient, data.user.id);
    res.json({ data: { token: data.session.access_token, user: profile } });
  }));

  router.use(asyncRoute(async (req, _res, next) => {
    if (
      req.path === '/health'
      || req.path === '/auth/register'
      || req.path === '/auth/login'
    ) return next();
    const header = req.get('authorization') || '';
    const match = header.match(/^Bearer\s+(.+)$/i);
    if (!match) throw new ApiError(401, 'A valid access token is required.');

    const { data, error } = await authClient.auth.getUser(match[1]);
    if (error || !data.user) throw new ApiError(401, 'Your session is invalid or has expired.');
    req.user = data.user;
    req.profile = await loadProfile(adminClient, data.user.id);
    return next();
  }));

  router.post('/auth/logout', asyncRoute(async (req, res) => {
    const token = (req.get('authorization') || '').replace(/^Bearer\s+/i, '');
    const { error } = await adminClient.auth.admin.signOut(token, 'local');
    if (error) throw error;
    res.json({ message: 'Signed out successfully.' });
  }));

  router.get('/auth/me', (req, res) => res.json({ data: req.profile }));

  router.put('/auth/profile', asyncRoute(async (req, res) => {
    const body = parse(z.object({
      name: z.string().trim().min(1).max(120),
      student_id: z.string().trim().max(80).nullable().optional(),
    }), req.body);
    const { data, error } = await adminClient
      .from('profiles')
      .update({
        name: body.name,
        student_id: body.student_id || null,
      })
      .eq('id', req.user.id)
      .select(profileFields)
      .single();
    if (error) throw error;
    res.json({ data });
  }));

  router.get('/announcements', asyncRoute(async (req, res) => {
    let query = adminClient
      .from('announcements')
      .select(announcementFields)
      .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
      .order('is_pinned', { ascending: false })
      .order('created_at', { ascending: false });
    if (typeof req.query.category === 'string') query = query.eq('category', req.query.category);
    if (req.query.pinned === 'true') query = query.eq('is_pinned', true);
    const { data, error } = await query;
    if (error) throw error;
    res.json(data);
  }));

  const announcementSchema = z.object({
    title: z.string().trim().min(1).max(200),
    body: z.string().trim().min(1).max(10000),
    category: z.string().trim().min(1).max(100),
    priority: z.enum(['low', 'medium', 'high']),
    is_pinned: z.boolean(),
    expires_at: z.string().datetime().nullable(),
  });

  router.post('/announcements', requireAdmin, asyncRoute(async (req, res) => {
    const body = parse(announcementSchema, req.body);
    const { data, error } = await adminClient
      .from('announcements')
      .insert({ ...body, created_by: req.user.id })
      .select(announcementFields)
      .single();
    if (error) throw error;
    res.status(201).json({ data });
  }));

  router.put('/announcements/:id', requireAdmin, asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid announcement ID is required.');
    const body = parse(announcementSchema, req.body);
    const { data, error } = await adminClient
      .from('announcements')
      .update(body)
      .eq('id', id)
      .select(announcementFields)
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Announcement not found.');
    res.json({ data });
  }));

  router.delete('/announcements/:id', requireAdmin, asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid announcement ID is required.');
    const { data, error } = await adminClient
      .from('announcements')
      .delete()
      .eq('id', id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Announcement not found.');
    res.status(204).end();
  }));

  router.get('/events', asyncRoute(async (req, res) => {
    let query = adminClient
      .from('events')
      .select(eventFields)
      .order('date', { ascending: true })
      .order('time_start', { ascending: true });
    if (typeof req.query.category === 'string') query = query.eq('category', req.query.category);
    const { data, error } = await query;
    if (error) throw error;
    res.json(data.map(eventDto));
  }));

  const eventDateSchema = z.string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .refine((value) => {
      const parsed = new Date(`${value}T00:00:00.000Z`);
      return !Number.isNaN(parsed.valueOf()) && parsed.toISOString().slice(0, 10) === value;
    }, 'Enter a valid calendar date.');
  const eventTimeSchema = z.string()
    .regex(/^\d{2}:\d{2}$/)
    .refine((value) => {
      const [hours, minutes] = value.split(':').map(Number);
      return hours <= 23 && minutes <= 59;
    }, 'Enter a valid 24-hour time.');

  const eventSchema = z.object({
    title: z.string().trim().min(1).max(200),
    description: z.string().trim().max(10000),
    location: z.string().trim().min(1).max(200),
    date: eventDateSchema,
    time_start: eventTimeSchema,
    category: z.string().trim().min(1).max(100),
    capacity: z.number().int().min(1).max(100000),
    is_free: z.boolean(),
  });

  router.post('/events', requireAdmin, asyncRoute(async (req, res) => {
    const body = parse(eventSchema, req.body);
    const { data, error } = await adminClient
      .from('events')
      .insert({ ...body, organizer_id: req.user.id })
      .select(eventFields)
      .single();
    if (error) throw error;
    res.status(201).json({ data: eventDto(data) });
  }));

  router.put('/events/:id', requireAdmin, asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid event ID is required.');
    const body = parse(eventSchema, req.body);
    const { data, error } = await adminClient
      .from('events')
      .update(body)
      .eq('id', id)
      .select(eventFields)
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Event not found.');
    res.json({ data: eventDto(data) });
  }));

  router.delete('/events/:id', requireAdmin, asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid event ID is required.');
    const { data, error } = await adminClient
      .from('events')
      .delete()
      .eq('id', id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Event not found.');
    res.status(204).end();
  }));

  router.post('/events/:id/rsvp', asyncRoute(async (req, res) => {
    const eventId = Number(req.params.id);
    if (!Number.isSafeInteger(eventId) || eventId < 1) throw new ApiError(422, 'A valid event ID is required.');
    const { data, error } = await adminClient.rpc('create_event_rsvp', {
      p_event_id: eventId,
      p_user_id: req.user.id,
    });
    if (error) {
      if (/already RSVP/i.test(error.message)) throw new ApiError(409, error.message);
      if (/full/i.test(error.message)) throw new ApiError(409, error.message);
      if (/not found/i.test(error.message)) throw new ApiError(404, 'Event not found.');
      throw error;
    }
    res.status(201).json(data);
  }));

  router.get('/schedule', asyncRoute(async (req, res) => {
    const { data, error } = await adminClient
      .from('schedule_classes')
      .select('day,subject_code,subject_name,room,time_start,time_end,instructor,units,school_year,semester')
      .eq('student_id', req.user.id)
      .order('time_start', { ascending: true });
    if (error) throw error;

    const weeklySchedule = days.map((day) => ({
      day,
      classes: data.filter((item) => item.day === day).map((item) => ({
        subject_code: item.subject_code,
        subject_name: item.subject_name,
        room: item.room,
        time_start: item.time_start,
        time_end: item.time_end,
        instructor: item.instructor,
      })),
    }));
    res.json({
      student: { id: req.profile.id, name: req.profile.name },
      weekly_schedule: weeklySchedule,
      summary: {
        total_subjects: new Set(data.map((item) => item.subject_code)).size,
        total_units: data.reduce((total, item) => total + item.units, 0),
        total_hours: data.reduce((total, item) => {
          const [startHour, startMinute] = item.time_start.split(':').map(Number);
          const [endHour, endMinute] = item.time_end.split(':').map(Number);
          return total + Math.max(0, (endHour * 60 + endMinute - startHour * 60 - startMinute) / 60);
        }, 0),
        school_year: data[0]?.school_year || currentAcademicYear(),
        semester: data[0]?.semester || '1st',
      },
    });
  }));

  router.get('/notifications', asyncRoute(async (req, res) => {
    let query = adminClient
      .from('notifications')
      .select(notificationFields)
      .eq('user_id', req.user.id)
      .order('created_at', { ascending: false });
    if (req.query.unread_only === 'true') query = query.eq('is_read', false);
    if (typeof req.query.type === 'string') query = query.eq('type', req.query.type);

    const [{ data, error }, { count, error: countError }] = await Promise.all([
      query,
      adminClient
        .from('notifications')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', req.user.id)
        .eq('is_read', false),
    ]);
    if (error) throw error;
    if (countError) throw countError;
    res.json({ notifications: data, unread_count: count || 0 });
  }));

  router.put('/notifications/:id/read', asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid notification ID is required.');
    const { data, error } = await adminClient
      .from('notifications')
      .update({ is_read: true, read_at: new Date().toISOString() })
      .eq('id', id)
      .eq('user_id', req.user.id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Notification not found.');
    res.json({ message: 'Notification marked as read.' });
  }));

  router.delete('/notifications/:id', asyncRoute(async (req, res) => {
    if (req.profile.role !== 'admin') {
      throw new ApiError(403, 'Administrator access is required.');
    }
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid notification ID is required.');
    const { data, error } = await adminClient
      .from('notifications')
      .delete()
      .eq('id', id)
      .eq('user_id', req.user.id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Notification not found.');
    res.status(204).end();
  }));

  router.get('/admin/notifications', requireAdmin, asyncRoute(async (_req, res) => {
    const { data, error } = await adminClient
      .from('notifications')
      .select('broadcast_id,title,message,type,created_at')
      .not('broadcast_id', 'is', null)
      .order('created_at', { ascending: false })
      .limit(500);
    if (error) throw error;
    const broadcasts = new Map();
    for (const notification of data) {
      if (!broadcasts.has(notification.broadcast_id)) {
        broadcasts.set(notification.broadcast_id, {
          id: notification.broadcast_id,
          title: notification.title,
          message: notification.message,
          type: notification.type,
          created_at: notification.created_at,
        });
      }
    }
    res.json([...broadcasts.values()]);
  }));

  const broadcastNotificationSchema = z.object({
    title: z.string().trim().min(1).max(200),
    message: z.string().trim().min(1).max(10000),
    type: z.string().trim().min(1).max(40),
  });

  router.post('/admin/notifications', requireAdmin, asyncRoute(async (req, res) => {
    const body = parse(broadcastNotificationSchema, req.body);
    const { data: profiles, error: profilesError } = await adminClient
      .from('profiles')
      .select('id');
    if (profilesError) throw profilesError;
    if (!profiles.length) throw new ApiError(409, 'There are no registered users to notify.');

    const broadcastId = randomUUID();
    const rows = profiles.map((profile) => ({
      user_id: profile.id,
      broadcast_id: broadcastId,
      ...body,
    }));
    const { error } = await adminClient.from('notifications').insert(rows);
    if (error) throw error;
    res.status(201).json({
      data: { id: broadcastId, ...body, recipient_count: rows.length },
    });
  }));

  router.put('/admin/notifications/:id', requireAdmin, asyncRoute(async (req, res) => {
    const body = parse(broadcastNotificationSchema, req.body);
    const { data, error } = await adminClient
      .from('notifications')
      .update(body)
      .eq('broadcast_id', req.params.id)
      .select('broadcast_id');
    if (error) throw error;
    if (!data.length) throw new ApiError(404, 'Notification broadcast not found.');
    res.json({ data: { id: req.params.id, ...body } });
  }));

  router.delete('/admin/notifications/:id', requireAdmin, asyncRoute(async (req, res) => {
    const { data, error } = await adminClient
      .from('notifications')
      .delete()
      .eq('broadcast_id', req.params.id)
      .select('broadcast_id');
    if (error) throw error;
    if (!data.length) throw new ApiError(404, 'Notification broadcast not found.');
    res.status(204).end();
  }));

  router.get('/chatbot/messages', asyncRoute(async (req, res) => {
    const { data, error } = await adminClient
      .from('chatbot_messages')
      .select('id,message,response,conversation_id,tokens_used,created_at')
      .eq('user_id', req.user.id)
      .order('created_at', { ascending: true })
      .limit(500);
    if (error) throw error;
    res.json(data);
  }));

  router.post('/chatbot/messages', asyncRoute(async (req, res) => {
    const body = parse(z.object({
      message: z.string().trim().min(1).max(10000),
      response: z.string().max(10000).nullable().optional(),
      conversation_id: z.string().max(120).nullable().optional(),
      tokens_used: z.number().int().nonnegative().nullable().optional(),
    }), req.body);
    const { data, error } = await adminClient
      .from('chatbot_messages')
      .insert({ ...body, user_id: req.user.id })
      .select('id,message,response,conversation_id,tokens_used,created_at')
      .single();
    if (error) throw error;
    res.status(201).json({ data });
  }));

  router.delete('/chatbot/messages/:id', asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid chatbot message ID is required.');
    const { data, error } = await adminClient
      .from('chatbot_messages')
      .delete()
      .eq('id', id)
      .eq('user_id', req.user.id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Chatbot message not found.');
    res.status(204).end();
  }));

  router.use('/students', requireAdmin);

  router.get('/students', asyncRoute(async (req, res) => {
    const page = Math.max(1, Number.parseInt(req.query.page, 10) || 1);
    const perPage = Math.min(100, Math.max(1, Number.parseInt(req.query.per_page, 10) || 10));
    const start = (page - 1) * perPage;
    let query = adminClient
      .from('students')
      .select('id,name,email,course,year_level,student_number,created_at', { count: 'exact' })
      .order('name', { ascending: true })
      .range(start, start + perPage - 1);
    if (typeof req.query.search === 'string' && req.query.search.trim()) {
      const search = req.query.search.trim().replace(/[,%()]/g, ' ').slice(0, 100);
      query = query.or(`name.ilike.%${search}%,email.ilike.%${search}%,course.ilike.%${search}%`);
    }
    const { data, count, error } = await query;
    if (error) throw error;
    const total = count || 0;
    res.json({
      data,
      total,
      last_page: Math.max(1, Math.ceil(total / perPage)),
    });
  }));

  router.get('/students/:id', asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid student ID is required.');
    const { data, error } = await adminClient
      .from('students')
      .select('id,name,email,course,year_level,student_number,created_at')
      .eq('id', id)
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Student not found.');
    res.json(data);
  }));

  const studentSchema = z.object({
    name: z.string().trim().min(1).max(120),
    email: z.string().trim().email().max(254),
    course: z.string().trim().min(1).max(160),
    year_level: z.number().int().min(1).max(8),
    student_number: z.string().trim().max(80).nullable().optional(),
  });

  router.post('/students', asyncRoute(async (req, res) => {
    const body = parse(studentSchema, req.body);
    const { data, error } = await adminClient
      .from('students')
      .insert(body)
      .select('id,name,email,course,year_level,student_number,created_at')
      .single();
    if (error) throw error;
    res.status(201).json({ data });
  }));

  router.put('/students/:id', asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid student ID is required.');
    const body = parse(studentSchema, req.body);
    const { data, error } = await adminClient
      .from('students')
      .update(body)
      .eq('id', id)
      .select('id,name,email,course,year_level,student_number,created_at')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Student not found.');
    res.json({ data });
  }));

  router.delete('/students/:id', asyncRoute(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isSafeInteger(id) || id < 1) throw new ApiError(422, 'A valid student ID is required.');
    const { data, error } = await adminClient
      .from('students')
      .delete()
      .eq('id', id)
      .select('id')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new ApiError(404, 'Student not found.');
    res.status(204).end();
  }));

  app.use('/api/v1', router);
  app.use((req, res) => res.status(404).json({ message: `Route not found: ${req.method} ${req.path}` }));
  app.use((error, _req, res, _next) => {
    const status = Number.isInteger(error.status)
      ? error.status
      : error.code === '23505'
        ? 409
        : 500;
    if (status >= 500) console.error(error);
    res.status(status).json({
      message: status >= 500 ? 'An unexpected server error occurred.' : getErrorMessage(error),
      ...(error.errors ? { errors: error.errors } : {}),
    });
  });

  return app;
}
