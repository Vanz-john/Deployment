# CampusConnect

CampusConnect is a Flutter web client backed by a Node.js API on Railway and a
Supabase Postgres database with Supabase Auth.

## Architecture

- `lib/`: Flutter web and mobile client.
- `backend/`: Express API, Supabase migration, and API tests.
- Admins manage students, announcements, events, and notification broadcasts.
  Students can view campus content and only their own notifications and chatbot
  history.
- New registrations always create student accounts. Promote trusted admins
  directly in Supabase; the client cannot grant itself admin privileges.

## Deploy step by step

### 1. Push the project to GitHub

Push the repository root containing this README, `lib/`, and `backend/`. Do not
commit `.env` files, Supabase service-role keys, or other credentials.

### 2. Create and configure Supabase

1. Create a Supabase project and save its project URL, anon/publishable key, and
   service-role key.
2. In **SQL Editor**, run
   `backend/supabase/migrations/202612160001_initial_schema.sql`, then
   `backend/supabase/migrations/202612170001_admin_content_and_chat_history.sql`.
3. In **Authentication → Sign In / Providers → Email**, enable email/password.
   For immediate sign-in after registration, disable email confirmation. If you
   keep confirmation enabled, the API tells new users to confirm before logging
   in.

Never put the service-role key in Flutter, Render, GitHub, or any public client.
It belongs only in Railway's backend environment.

### 3. Deploy the API to Railway

1. Create a Railway project from the GitHub repository.
2. Set the service root directory to `backend` (the start command is `npm start`).
   The API requires Node.js 22 or later.
3. Add these Railway variables:

   | Variable | Value |
   | --- | --- |
   | `SUPABASE_URL` | Supabase project URL |
   | `SUPABASE_ANON_KEY` | Supabase anon/publishable key |
   | `SUPABASE_SERVICE_ROLE_KEY` | Supabase service-role key |
   | `CORS_ORIGINS` | Your Render site origin, added after step 4 |

4. Generate a Railway public domain. Verify
   `https://YOUR-RAILWAY-DOMAIN/api/v1/health` returns `{"status":"ok"}`.

### 4. Deploy the Flutter web client to Render

1. Create a **Static Site** from the same GitHub repository.
2. Set the build command to:

   ```sh
   git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$HOME/flutter"
   export PATH="$HOME/flutter/bin:$PATH"
   flutter pub get
   flutter build web --release --no-wasm-dry-run --dart-define=API_BASE_URL="$API_BASE_URL"
   ```

3. Set the publish directory to `build/web`.
4. Add the Render build environment variable `API_BASE_URL` with
   `https://YOUR-RAILWAY-DOMAIN/api/v1`.
5. Add a rewrite rule from `/*` to `/index.html`. This lets Flutter routes such
   as `/students` load when refreshed directly.
6. After Render gives you the site URL, set Railway's `CORS_ORIGINS` to that
   exact origin (for example, `https://campusconnect.onrender.com`) and redeploy
   the API.

For local development, the API defaults to `http://127.0.0.1:3000/api/v1`.
Override it with `--dart-define=API_BASE_URL=http://localhost:3000/api/v1`.

### 5. Create the first administrator

1. Register your own account through the deployed Render site.
2. In Supabase **SQL Editor**, promote that account using its registered email:

   ```sql
   update public.profiles
   set role = 'admin'
   where email = lower('your-email@example.com');
   ```

3. Sign out and sign back in. Admin accounts open the student directory;
   regular registrations open the student campus home.

### 6. Verify the deployment

- Health endpoint responds with `{"status":"ok"}`.
- A new student can register, sign in, and update their profile.
- Announcements and events load from Supabase; RSVP is limited to one per
  account and respects event capacity.
- Admins can create, edit, and delete announcements and events and send,
  update, or remove notification broadcasts. These write operations are
  enforced by the API, not only hidden in the Flutter UI.
- Regular users see only their own notifications and can mark them as read.
  Chatbot history is scoped to the signed-in user; this schema/API stores
  messages but does not provide a chatbot reply engine or chat UI.
- Notifications and schedule are scoped to the signed-in account.
- A student cannot access `/api/v1/students`; the first promoted admin can.

## Run and test locally

API:

```powershell
cd backend
Copy-Item .env.example .env
# Fill in local Supabase values in backend/.env
npm install
npm test
npm start
```

Flutter:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

The `students` table stores student-directory records, while Supabase Auth and
`profiles` store account identities. The included SQL migration seeds example
announcements and events; replace those entries with your campus content before
launching to real users.
