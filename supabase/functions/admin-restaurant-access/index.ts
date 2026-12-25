import { createClient } from "npm:@supabase/supabase-js@2";

// Accesos de administrador a las cuentas de restaurantes (solo super administrador):
//  - action = "enter_panel": código de un solo uso para entrar al portal /restaurantes/ con una cuenta
//    temporal de Express del entorno elegido en el panel (`channel`). No usa las cuentas del local: en
//    Producción se ve Producción y en Prueba, Prueba, aunque el local no tenga cuenta en ese entorno.
//  - sin action: cambiar el correo de acceso y/o generar una contraseña temporal para un usuario del
//    restaurante.
// Cada uso queda registrado en admin_restaurant_access_log.

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

function temporaryPassword() {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
  const bytes = crypto.getRandomValues(new Uint8Array(14));
  return Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("") + "7";
}

// Marca de las dos cuentas de acceso temporal (una por entorno) en account_runtime_bindings.source.
const accessSource = "restaurant_panel_access";

// deno-lint-ignore no-explicit-any
type Service = any;

/** En Prueba solo entran las cuentas del grupo de probadores: sin él, el portal rechaza el acceso. */
async function joinPreviewGroup(service: Service, userId: string): Promise<boolean> {
  const { data: group } = await service.from("audit_test_groups")
    .select("id").eq("slug", "qa-core").eq("active", true).maybeSingle();
  if (!group) return false;
  const { error } = await service.from("audit_test_group_members").upsert(
    { group_id: group.id, user_id: userId, role: "passenger", enabled: true },
    { onConflict: "user_id" },
  );
  if (error) console.error(error);
  return !error;
}

/** Cuenta de Express para el acceso temporal del entorno. Se crea la primera vez; nadie conoce su contraseña. */
async function temporaryAccount(
  service: Service,
  environment: string,
  zoneId: string,
): Promise<{ userId: string; email: string } | { error: string }> {
  const { data: binding, error } = await service.from("account_runtime_bindings")
    .select("user_id").eq("source", accessSource).eq("environment", environment).limit(1).maybeSingle();
  if (error) return { error: "No se pudo comprobar la cuenta temporal" };
  if (binding) {
    const { data } = await service.auth.admin.getUserById(binding.user_id);
    if (!data?.user?.email) return { error: "La cuenta temporal no está disponible" };
    return { userId: binding.user_id, email: data.user.email };
  }
  const label = environment === "preview" ? "Prueba" : "Producción";
  const email = `acceso-${environment}@panel.expressviajes.online`;
  const { data: created, error: createError } = await service.auth.admin.createUser({
    email,
    password: temporaryPassword() + temporaryPassword(),
    email_confirm: true,
    user_metadata: { full_name: `Acceso temporal Express · ${label}`, express_account_type: "restaurant" },
  });
  if (createError || !created?.user) return { error: "No se pudo crear la cuenta temporal" };
  const userId = created.user.id;
  const { error: profileError } = await service.from("users").upsert({
    id: userId,
    full_name: `Acceso temporal Express · ${label}`,
    active_mode: "passenger",
    account_status: "active",
    last_zone_id: zoneId,
  }, { onConflict: "id" });
  const { error: bindingError } = profileError ? { error: profileError } : await service
    .from("account_runtime_bindings")
    .insert({ user_id: userId, environment, source: accessSource });
  if (bindingError) {
    console.error(bindingError);
    await service.auth.admin.deleteUser(userId);
    return { error: "No se pudo preparar la cuenta temporal" };
  }
  return { userId, email };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData?.user) return json({ error: "Sesión no válida" }, 401);
    const caller = userData.user;

    const { data: isAdmin, error: adminError } = await userClient.rpc("is_admin");
    if (adminError || isAdmin !== true) {
      return json({ error: "Solo un administrador general puede hacer esto" }, 403);
    }

    const body = await req.json().catch(() => ({}));
    const action = String(body?.action ?? "");
    const merchantId = String(body?.merchant_id ?? "");
    if (!/^[0-9a-f-]{36}$/i.test(merchantId)) return json({ error: "Restaurante no válido" }, 400);

    const channel = String(body?.channel ?? "");
    if (channel && channel !== "preview" && channel !== "production") {
      return json({ error: "Entorno no válido" }, 400);
    }

    const service = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: merchant } = await service
      .from("marketplace_merchants")
      .select("id,name,zone_id")
      .eq("id", merchantId)
      .maybeSingle();
    if (!merchant) return json({ error: "Restaurante no encontrado" }, 404);

    // ---- Entrar al panel del restaurante (acceso temporal) ----
    if (action === "enter_panel") {
      // El entorno es el elegido en el panel. Una app del panel anterior no lo envía: el de quien llama.
      let environment = channel;
      if (!environment) {
        const { data: own } = await service.from("account_runtime_bindings")
          .select("environment").eq("user_id", caller.id).maybeSingle();
        environment = own?.environment === "preview" ? "preview" : "production";
      }
      const { data: allowed, error: allowedError } = await userClient.rpc("admin_environment_allowed", {
        p_channel: environment,
      });
      if (allowedError || allowed !== true) {
        return json({ error: "Tu cuenta no puede entrar a ese entorno" }, 403);
      }

      const access = await temporaryAccount(service, environment, merchant.zone_id);
      if ("error" in access) return json({ error: access.error }, 500);
      const { userId: accessUserId, email } = access;
      if (environment === "preview" && !(await joinPreviewGroup(service, accessUserId))) {
        return json({ error: "No se pudo preparar el acceso de Prueba" }, 500);
      }

      // La cuenta temporal solo pertenece al local que se abre ahora.
      const { error: clearError } = await service.from("marketplace_merchant_users")
        .update({ active: false }).eq("user_id", accessUserId).neq("merchant_id", merchantId);
      const { error: memberError } = clearError ? { error: clearError } : await service
        .from("marketplace_merchant_users")
        .upsert({ merchant_id: merchantId, user_id: accessUserId, role: "owner", active: true }, {
          onConflict: "merchant_id,user_id",
        });
      if (memberError) {
        console.error(memberError);
        return json({ error: "No se pudo abrir este local en el entorno elegido" }, 409);
      }
      const { data: link, error: linkError } = await service.auth.admin.generateLink({
        type: "magiclink",
        email,
      });
      const tokenHash = link?.properties?.hashed_token;
      if (linkError || !tokenHash) return json({ error: "No se pudo crear el acceso temporal" }, 500);
      await service.from("admin_restaurant_access_log").insert({
        admin_id: caller.id,
        merchant_id: merchantId,
        target_user_id: accessUserId,
        action: "enter_panel",
      });
      return json({ ok: true, token_hash: tokenHash, environment, merchant_name: merchant.name, minutes: 30 });
    }

    // ---- Cambiar correo de acceso / contraseña temporal ----
    const userId = String(body?.user_id ?? "");
    if (!/^[0-9a-f-]{36}$/i.test(userId)) return json({ error: "Usuario no válido" }, 400);
    const { data: membership } = await service
      .from("marketplace_merchant_users")
      .select("user_id")
      .eq("merchant_id", merchantId)
      .eq("user_id", userId)
      .maybeSingle();
    if (!membership) return json({ error: "Ese usuario no pertenece al restaurante" }, 404);

    const newEmail = String(body?.new_email ?? "").trim().toLowerCase();
    const generate = body?.generate_password === true;
    if (!newEmail && !generate) return json({ error: "No hay nada que cambiar" }, 400);
    if (newEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(newEmail)) {
      return json({ error: "Correo no válido" }, 400);
    }

    const update: Record<string, unknown> = {};
    if (newEmail) {
      update.email = newEmail;
      update.email_confirm = true;
    }
    let password: string | undefined;
    if (generate) {
      password = temporaryPassword();
      update.password = password;
    }
    const { data: updated, error: updateError } = await service.auth.admin.updateUserById(userId, update);
    if (updateError) return json({ error: updateError.message }, 400);
    if (newEmail) {
      await service.from("users").update({ email: newEmail }).eq("id", userId);
    }
    await service.from("admin_restaurant_access_log").insert({
      admin_id: caller.id,
      merchant_id: merchantId,
      target_user_id: userId,
      action: generate ? "temporary_password" : "change_email",
    });
    return json({ ok: true, email: updated?.user?.email ?? newEmail, temporary_password: password });
  } catch (error) {
    console.error(error);
    return json({ error: "No se pudo completar la acción" }, 500);
  }
});
