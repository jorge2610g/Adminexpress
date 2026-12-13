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
  const oldEmail = String(check.old_email ?? '').trim();
  if (oldEmail && oldEmail.toLowerCase() === newEmail) {
    return respond({ error: 'El correo nuevo es igual al actual.' }, 400);
  }
  if (check.email_in_use === true) {
    return respond({ error: 'Ese correo ya pertenece a otra cuenta de Express.' }, 409);
  }
  // Sin identidad de correo y sin Gmail, el conductor no tendría cómo entrar: se fuerza contraseña.
  if (check.has_email_identity !== true && !newEmail.endsWith('@gmail.com')) generatePassword = true;

  const password = generatePassword ? temporaryPassword() : undefined;
  const updates: Record<string, unknown> = { email: newEmail, email_confirm: true };
  if (password) updates.password = password;
  const { error: updateError } = await admin.auth.admin.updateUserById(userId, updates);
  if (updateError) {
    const msg = String(updateError.message ?? '').toLowerCase();
    if (msg.includes('already') || msg.includes('registered') || msg.includes('exists')) {
      return respond({ error: 'Ese correo ya pertenece a otra cuenta de Express.' }, 409);
    }
    return respond({ error: 'Supabase no pudo actualizar el correo.' }, 400);
  }

  const { data: result, error: finalizeError } = await admin.rpc('admin_driver_email_change_finalize', {
    p_user_id: userId,
    p_old_email: oldEmail,
    p_new_email: newEmail,
    p_actor: identity.user.id,
  });
  if (finalizeError) {
    return respond({
      error: 'El correo se cambió, pero no se pudieron cerrar las sesiones ni quitar los accesos del correo anterior. Avisa al equipo técnico.',
      user_id: userId,
      email: newEmail,
      temporary_password: password ?? null,
    }, 500);
  }

  return respond({
    user_id: userId,
    old_email: oldEmail || null,
    email: newEmail,
    temporary_password: password ?? null,
    removed_identities: result?.removed_identities ?? 0,
    closed_sessions: result?.closed_sessions ?? 0,
    password_disclosure: password
      ? 'Se muestra una sola vez. Entrégala al conductor por un canal seguro.'
      : null,
  });
});
