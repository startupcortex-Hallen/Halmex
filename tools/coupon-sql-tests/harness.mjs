import { PGlite } from '@electric-sql/pglite';
import { readFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
export const migrationsDir = join(__dirname, '..', '..', 'supabase', 'migrations');

export function migrationFiles() {
  return readdirSync(migrationsDir)
    .filter((name) => name.endsWith('.sql'))
    .sort();
}

function preprocess(sql) {
  return sql
    .replace(/^\uFEFF/, '')
    .split(/\r?\n/)
    .filter((line) => !/^\s*create extension if not exists/i.test(line))
    .join('\n');
}

async function createStubs(db) {
  await db.exec(`
    create role anon;
    create role authenticated;
    create role service_role;

    create schema auth;
    create table auth.users (
      id uuid primary key default gen_random_uuid(),
      email text,
      raw_user_meta_data jsonb not null default '{}'::jsonb,
      email_confirmed_at timestamptz,
      created_at timestamptz not null default now()
    );
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
    $$;
    create function auth.role() returns text language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claim.role', true), ''), current_user)
    $$;

    create schema storage;
    create table storage.buckets (
      id text primary key,
      name text not null,
      public boolean not null default false,
      file_size_limit bigint,
      allowed_mime_types text[],
      created_at timestamptz not null default now()
    );
    create table storage.objects (
      id uuid primary key default gen_random_uuid(),
      bucket_id text references storage.buckets(id),
      name text,
      owner uuid,
      metadata jsonb,
      created_at timestamptz not null default now(),
      updated_at timestamptz not null default now()
    );
    alter table storage.objects enable row level security;
    create function storage.foldername(name text) returns text[] language sql immutable as $$
      select case
        when array_length(string_to_array(name, '/'), 1) > 1
          then (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1]
        else array[]::text[]
      end
    $$;
    create function storage.filename(name text) returns text language sql immutable as $$
      select (string_to_array(name, '/'))[array_length(string_to_array(name, '/'), 1)]
    $$;

    create schema vault;
    create table vault.decrypted_secrets (name text, decrypted_secret text);

    create schema cron;
    create table cron.job (
      jobid bigserial primary key,
      jobname text,
      schedule text,
      command text
    );
    create function cron.schedule(job_name text, schedule text, command text) returns bigint
    language sql as $$
      insert into cron.job(jobname, schedule, command)
      values (job_name, schedule, command)
      returning jobid
    $$;
    create function cron.unschedule(job_id bigint) returns boolean
    language sql as $$
      delete from cron.job where jobid = job_id returning true
    $$;

    create schema net;
    create function net.http_post(
      url text,
      headers jsonb default '{}'::jsonb,
      body jsonb default '{}'::jsonb
    ) returns bigint language sql as $$ select 1::bigint $$;

    create schema extensions;

    grant usage on schema public, auth, storage, vault, cron, net to anon, authenticated, service_role;
    grant all on storage.objects, storage.buckets to anon, authenticated, service_role;
    grant select on auth.users to anon, authenticated, service_role;

    alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
    alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
    alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
  `);

  try {
    await db.exec('create publication supabase_realtime;');
  } catch (error) {
    if (!/already exists/i.test(String(error?.message ?? error))) {
      console.warn('publication stub:', error?.message ?? error);
    }
  }
}

export async function createBaseDatabase() {
  const db = new PGlite();
  await createStubs(db);
  return db;
}

export async function applyMigration(db, file, { verbose = false } = {}) {
  const raw = readFileSync(join(migrationsDir, file), 'utf8');
  const sql = preprocess(raw);
  try {
    await db.exec(sql);
    if (verbose) console.log('applied', file);
  } catch (error) {
    console.error(`Migration failed: ${file}`);
    console.error(error?.message ?? error);
    throw new Error(`Migration failed: ${file}: ${error?.message ?? error}`);
  }
}

export async function createDatabase({ verbose = false, before } = {}) {
  const db = await createBaseDatabase();
  const applied = [];
  for (const file of migrationFiles()) {
    if (before && !before(file)) continue;
    await applyMigration(db, file, { verbose });
    applied.push(file);
  }
  return { db, applied };
}

export async function actAs(db, role, userId = null) {
  await db.exec('reset role;');
  await db.query(`select set_config('request.jwt.claim.sub', $1, false)`, [userId ?? '']);
  await db.query(`select set_config('request.jwt.claim.role', $1, false)`, [role]);
  if (role !== 'postgres') {
    await db.exec(`set role ${role};`);
  }
}

export async function asService(db) {
  await db.exec('reset role;');
  await db.query(`select set_config('request.jwt.claim.sub', '', false)`);
  await db.query(`select set_config('request.jwt.claim.role', 'service_role', false)`);
}

export async function asAnon(db) {
  await actAs(db, 'anon', null);
}

export async function asUser(db, userId) {
  await actAs(db, 'authenticated', userId);
}

export async function resetRole(db) {
  await db.exec('reset role;');
  await db.query(`select set_config('request.jwt.claim.sub', '', false)`);
  await db.query(`select set_config('request.jwt.claim.role', '', false)`);
}

export async function expectError(db, sql, params, matcher) {
  try {
    await db.query(sql, params);
  } catch (error) {
    const message = String(error?.message ?? error);
    if (matcher && !matcher.test(message)) {
      throw new Error(`Expected error matching ${matcher}, got: ${message}`);
    }
    return message;
  }
  throw new Error(`Expected query to fail: ${sql}`);
}

export function assert(condition, message) {
  if (!condition) throw new Error(`Assertion failed: ${message}`);
}

export function assertEqual(actual, expected, message) {
  const a = JSON.stringify(actual);
  const b = JSON.stringify(expected);
  if (a !== b) {
    throw new Error(`Assertion failed: ${message}\n  expected: ${b}\n  actual:   ${a}`);
  }
}

