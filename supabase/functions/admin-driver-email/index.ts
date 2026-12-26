// Cambia el correo de un conductor EN LA MISMA cuenta (mismo uid: billetera, viajes,
// suscripción y verificación se conservan). Solo Admin puede invocarla.
// Nunca se escribe en logs la contraseña ni el token.
import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function respond(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function temporaryPassword(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%';
  const random = new Uint32Array(24);
  crypto.getRandomValues(random);
  return Array.from(random, value => chars[value % chars.length]).join('');
}

const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

Deno.serve(async req => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return respond({ error: 'Método no permitido.' }, 405);
  const authorization = req.headers.get('Authorization') ?? '';
  if (!authorization) return respond({ error: 'Inicia sesión como administrador.' }, 401);

  const url = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const caller = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false },
  });
  const token = authorization.replace(/^Bearer\s+/i, '').trim();
  const { data: identity, error: identityError } = await caller.auth.getUser(token);
  if (identityError || !identity.user) return respond({ error: 'Sesión vencida.' }, 401);
  const { data: isAdmin, error: adminError } = await caller.rpc('is_admin');
  if (adminError || isAdmin !== true) return respond({ error: 'Solo Admin puede cambiar el correo de un conductor.' }, 403);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return respond({ error: 'Datos inválidos.' }, 400); }
  const userId = String(body.user_id ?? '').trim();
  const newEmail = String(body.new_email ?? '').trim().toLowerCase();
  let generatePassword = body.generate_password === true;
  if (!uuidPattern.test(userId)) return respond({ error: 'Conductor inválido.' }, 400);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(newEmail) || newEmail.length > 254) {
    return respond({ error: 'Correo no válido.' }, 400);
  }

  const admin = createClient(url, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: check, error: checkError } = await admin.rpc('admin_driver_email_change_check', {
    p_user_id: userId,
    p_new_email: newEmail,
  });
  if (checkError || !check) return respond({ error: 'No se pudo verificar la cuenta del conductor.' }, 500);
  if (check.is_driver !== true) return respond({ error: 'Este usuario no es conductor.' }, 404);

  // Aislamiento por entorno y zona: quien no es super_admin solo toca su entorno y su zona.
  const { data: access, error: accessError } = await caller.rpc('admin_access_context');
  if (accessError || !access || access.allowed !== true) {
    return respond({ error: 'Solo Admin puede cambiar el correo de un conductor.' }, 403);
  }
  const driverEnv = String(check.environment ?? 'production');
  const allowedEnvs: string[] = Array.isArray(access.allowed_environments) ? access.allowed_environments : [];
  const outOfScope = access.role !== 'super_admin' && (
    !allowedEnvs.includes(driverEnv) ||
    (access.zone_id && check.zone_id && String(access.zone_id) !== String(check.zone_id)) ||
    (access.zone_id && !check.zone_id)
  );
  if (outOfScope) return respond({ error: 'Este conductor no pertenece a tu entorno o zona.' }, 403);
  if (access.role === 'super_admin' && !allowedEnvs.includes(driverEnv)) {
    return respond({ error: 'Este conductor no pertenece a tu entorno o zona.' }, 403);
  }

  const oldEmail = String(check.old_email ?? '').trim();
  if (!oldEmail) {
    return respond({ error: 'La cuenta no tiene correo actual; no se puede cambiar desde aquí.' }, 400);
  }
  if (oldEmail.toLowerCase() === newEmail) {
    return respond({ error: 'El correo nuevo es igual al actual.' }, 400);
  }
  // El correo lo ocupa otra cuenta: solo se borra si está vacía y el panel lo confirma.
  let released = false;
  if (check.email_in_use === true) {
    const { data: holder, error: holderError } = await admin.rpc('admin_email_holder_status', {
      p_driver_id: userId,
      p_email: newEmail,
    });
    if (holderError || !holder || holder.found !== true) {
      return respond({ error: 'Ese correo ya pertenece a otra cuenta de Express.' }, 409);
    }
    if (holder.empty !== true) {
      return respond({
        code: 'account_in_use',
        error: 'Ese correo ya pertenece a otra cuenta de Express que tiene actividad o un teléfono distinto. No se puede usar.',
      }, 409);
    }
    if (body.release_empty !== true) {
      return respond({
        code: 'empty_account',
        error: 'Ese correo tiene una cuenta vacía. Se puede borrar para cambiar el correo.',
        holder: { name: holder.name ?? null, created_at: holder.created_at ?? null },
      }, 409);
    }
    const { error: releaseError } = await admin.rpc('admin_release_empty_account', {
      p_driver_id: userId,
      p_email: newEmail,
      p_actor: identity.user.id,
    });
    if (releaseError) {
      return respond({ error: 'No se pudo borrar la cuenta vacía. No se cambió nada; intenta de nuevo.' }, 409);
    }
    released = true;
  }
  const afterRelease = (message: string) =>
    released ? `La cuenta vacía ya se borró, pero el correo no se cambió; puedes reintentar. ${message}` : message;
  // Sin identidad de correo y sin Gmail, el conductor no tendría cómo entrar: se fuerza contraseña.
  if (check.has_email_identity !== true && !/@(gmail|googlemail)\.com$/.test(newEmail)) generatePassword = true;

  const finalize = (stage: 'pre' | 'post') => admin.rpc('admin_driver_email_change_finalize', {
    p_user_id: userId,
    p_old_email: oldEmail,
    p_new_email: newEmail,
    p_actor: identity.user.id,
    p_stage: stage,
  });

  // (b) Antes de cambiar: quita identidades del correo viejo y cierra sesiones. Si el cambio
  // falla después, el correo no cambió y se puede reintentar sin problema.
  const { data: pre, error: preError } = await finalize('pre');
  if (preError) {
    return respond({
      error: afterRelease(released
        ? 'No se pudieron quitar los accesos del correo anterior.'
        : 'No se pudieron quitar los accesos del correo anterior. No se cambió nada; intenta de nuevo.'),
    }, 500);
  }

  // (c) Cambio del correo.
  const password = generatePassword ? temporaryPassword() : undefined;
  const updates: Record<string, unknown> = { email: newEmail, email_confirm: true };
  if (password) updates.password = password;
  const { error: updateError } = await admin.auth.admin.updateUserById(userId, updates);
  if (updateError) {
    const msg = String(updateError.message ?? '').toLowerCase();
    if (msg.includes('already') || msg.includes('registered') || msg.includes('exists')) {
      return respond({ error: afterRelease('Ese correo ya pertenece a otra cuenta de Express.') }, 409);
    }
    return respond({ error: afterRelease('Supabase no pudo actualizar el correo. Intenta de nuevo.') }, 400);
  }

  // (d) Repetición idempotente por si hubo un inicio de sesión con Google entre (b) y (c).
  // Es de mejor esfuerzo: un fallo aquí solo se avisa.
  const { data: post, error: postError } = await finalize('post');

  return respond({
    user_id: userId,
    old_email: oldEmail,
    email: newEmail,
    temporary_password: password ?? null,
    removed_identities: (pre?.removed_identities ?? 0) + (post?.removed_identities ?? 0),
    closed_sessions: (pre?.closed_sessions ?? 0) + (post?.closed_sessions ?? 0),
    warning: postError
      ? 'El correo se cambió, pero no se pudo repetir la limpieza final de accesos del correo anterior.'
      : null,
    password_disclosure: password
      ? 'Se muestra una sola vez. Entrégala al conductor por un canal seguro.'
      : null,
  });
});
