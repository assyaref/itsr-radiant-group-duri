// Admin user management (service role, server-side only).
// Every request is authorized here: the caller's JWT is verified with Supabase
// Auth and the caller's profile must be an ACTIVE administrator.
//
// Actions (POST JSON):
//   { action: "create", employee_number, full_name, email, department, role, phone_number?, password }
//   { action: "update", user_id, employee_number?, full_name?, email?, department?, role?, phone_number?, is_active? }
//   { action: "reset_password", user_id, password }
//   { action: "send_credentials", user_id, password }  (emails the user their
//     login credentials; password is supplied by the admin UI — freshly reset
//     ones, or the employee number used as the initial password)
import { bearerToken, corsHeaders, escapeHtml, json, readJsonObject, withErrorBoundary } from "../_shared/http.ts";
import { adminClient, verifyCaller } from "../_shared/supabase.ts";
import { authPassword, isPin, PIN_NOT_CONFIGURED, pinSupported } from "../_shared/password.ts";
import { smtpFrom, smtpTransport } from "../_shared/smtp.ts";
import { classifySendError, describeSendError } from "../_shared/smtp_errors.ts";
import { validateCreate, validateResetPassword, validateSendCredentials, validateUpdate } from "./validation.ts";

Deno.serve(withErrorBoundary("admin-users", async (req) => {
  const headers = corsHeaders(req.headers.get("origin"), Deno.env.get("ALLOWED_ORIGINS"));
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405, headers);

  const admin = adminClient();
  const caller = await verifyCaller(admin, bearerToken(req));
  if (!caller) return json({ error: "Not authenticated" }, 401, headers);
  const callerIsSuper = caller.role === "superadmin";
  if (caller.role !== "administrator" && !callerIsSuper) {
    return json({ error: "Administrator access required" }, 403, headers);
  }
  // Superadmin accounts are locked: nobody can create one, assign the role,
  // or change / deactivate / reset a superadmin through this function (the DB
  // trigger profiles_protect_superadmin enforces the same). To non-superadmins
  // a superadmin account does not exist at all.
  const LOCKED = { error: "Superadmin accounts cannot be modified" };
  const NOT_FOUND = { error: "User not found" };
  const lockedResponse = () => callerIsSuper ? json(LOCKED, 403, headers) : json(NOT_FOUND, 404, headers);

  const body = await readJsonObject(req);
  if (!body) return json({ error: "Invalid JSON body" }, 400, headers);
  if (typeof body.password === "string" && isPin(body.password) && !pinSupported(Deno.env.get("PIN_PEPPER"))) {
    return json({ error: PIN_NOT_CONFIGURED }, 503, headers);
  }

  try {
    switch (body.action) {
      case "create": {
        const v = validateCreate(body);
        if (!v.ok) return json({ error: v.error }, 400, headers);
        const d = v.value;
        if (d.role === "superadmin") return json({ error: "Invalid role" }, 400, headers);

        const { count: dupNo } = await admin.from("profiles").select("id", { count: "exact", head: true })
          .eq("employee_number", d.employee_number);
        const { count: dupEmail } = await admin.from("profiles").select("id", { count: "exact", head: true })
          .eq("email", d.email);
        if ((dupNo ?? 0) > 0 || (dupEmail ?? 0) > 0) {
          return json({ error: "Employee number or email already exists" }, 409, headers);
        }

        const { data: created, error: cErr } = await admin.auth.admin.createUser({
          email: d.email, password: await authPassword(d.password, Deno.env.get("PIN_PEPPER")), email_confirm: true,
        });
        if (cErr || !created.user) return json({ error: cErr?.message ?? "Could not create auth user" }, 400, headers);

        const { error: pErr } = await admin.from("profiles").insert({
          id: created.user.id, employee_number: d.employee_number, full_name: d.full_name,
          email: d.email, department: d.department, role: d.role, phone_number: d.phone_number,
        });
        if (pErr) {
          // Roll back the auth user so a retry is possible; log if that fails too.
          const { error: delErr } = await admin.auth.admin.deleteUser(created.user.id);
          if (delErr) console.error("admin-users rollback failed; orphan auth user", created.user.id, delErr.message);
          const dup = pErr.code === "23505";
          return json({ error: dup ? "Employee number or email already exists" : "Could not create profile: " + pErr.message },
            dup ? 409 : 400, headers);
        }
        return json({ id: created.user.id }, 201, headers);
      }

      case "update": {
        const v = validateUpdate(body);
        if (!v.ok) return json({ error: v.error }, 400, headers);
        const { user_id, changes } = v.value;

        const { data: target } = await admin.from("profiles").select("id, role, is_active, email, employee_number")
          .eq("id", user_id).maybeSingle();
        if (!target) return json({ error: "User not found" }, 404, headers);

        if (target.role === "superadmin") return lockedResponse();

        // Employee number is the login identifier: refuse duplicates up front
        // (the DB unique index is the backstop, mapped to 409 below).
        if (changes.employee_number && changes.employee_number !== target.employee_number) {
          const { count: dupNo } = await admin.from("profiles").select("id", { count: "exact", head: true })
            .eq("employee_number", changes.employee_number).neq("id", user_id);
          if ((dupNo ?? 0) > 0) return json({ error: "Employee number is already in use" }, 409, headers);
        }
        if (changes.role === "superadmin") return json({ error: "Invalid role" }, 400, headers);
        const demoting = changes.role !== undefined && changes.role !== "administrator" && target.role === "administrator";
        const deactivating = changes.is_active === false && target.is_active;
        if (user_id === caller.id && (demoting || deactivating)) {
          return json({ error: "You cannot remove your own administrator access" }, 400, headers);
        }
        if ((demoting || deactivating) && target.role === "administrator") {
          const { count } = await admin.from("profiles").select("id", { count: "exact", head: true })
            .eq("role", "administrator").eq("is_active", true);
          if ((count ?? 0) <= 1) return json({ error: "At least one active administrator is required" }, 400, headers);
        }

        if (changes.email && changes.email !== target.email) {
          const { error } = await admin.auth.admin.updateUserById(user_id, { email: changes.email, email_confirm: true });
          if (error) return json({ error: error.message }, 400, headers);
        }
        if (changes.is_active !== undefined && changes.is_active !== target.is_active) {
          const { error } = await admin.auth.admin.updateUserById(user_id, {
            ban_duration: changes.is_active ? "none" : "876000h",
          });
          if (error) return json({ error: error.message }, 400, headers);
        }
        const { error: uErr } = await admin.from("profiles").update(changes).eq("id", user_id);
        if (uErr) {
          if (uErr.code === "23505") {
            return json({ error: "Employee number or email is already in use" }, 409, headers);
          }
          return json({ error: uErr.message }, 400, headers);
        }
        return json({ ok: true }, 200, headers);
      }

      case "reset_password": {
        const v = validateResetPassword(body);
        if (!v.ok) return json({ error: v.error }, 400, headers);
        const { data: target } = await admin.from("profiles").select("id, role").eq("id", v.value.user_id).maybeSingle();
        if (!target) return json({ error: "User not found" }, 404, headers);
        if (target.role === "superadmin") return lockedResponse();
        const { error } = await admin.auth.admin.updateUserById(v.value.user_id, {
          password: await authPassword(v.value.password, Deno.env.get("PIN_PEPPER")),
        });
        if (error) return json({ error: error.message }, 400, headers);
        return json({ ok: true }, 200, headers);
      }

      case "send_credentials": {
        const v = validateSendCredentials(body);
        if (!v.ok) return json({ error: v.error }, 400, headers);
        const { data: target } = await admin.from("profiles")
          .select("id, role, is_active, email, full_name, employee_number")
          .eq("id", v.value.user_id).maybeSingle();
        if (!target) return json({ error: "User not found" }, 404, headers);
        if (target.role === "superadmin") return lockedResponse();
        if (!target.is_active) return json({ error: "User is deactivated" }, 400, headers);

        const { data: settingsRow } = await admin.from("app_settings")
          .select("smtp_host, smtp_port, smtp_secure, smtp_username, smtp_sender_name, smtp_sender_email, app_base_url")
          .eq("id", true).single();
        const { data: pw } = await admin.rpc("get_smtp_password");
        const transport = smtpTransport(settingsRow, typeof pw === "string" ? pw : null);
        if (!transport) return json({ error: "Email is not configured (SMTP settings incomplete)" }, 503, headers);

        const loginUrl = settingsRow?.app_base_url?.replace(/\/+$/, "") || null;
        const password = v.value.password; // never logged
        const text = [
          `Halo ${target.full_name},`,
          "",
          "Berikut kredensial login aplikasi ITSR Radiant Group Duri:",
          ...(loginUrl ? [`Login: ${loginUrl}`] : []),
          `Employee Number: ${target.employee_number}`,
          `Password: ${password}`,
          "",
          "Silakan login dan segera ganti password Anda demi keamanan.",
          "",
          "— ITSR Radiant Group Duri (automated message, please do not reply)",
        ].join("\n");
        const html = `<div style="font-family:Arial,sans-serif;font-size:14px;color:#1f2937">` +
          `<p>Halo ${escapeHtml(target.full_name)},</p>` +
          `<p>Berikut kredensial login aplikasi ITSR Radiant Group Duri:</p>` +
          (loginUrl ? `<p>Login: <a href="${escapeHtml(loginUrl)}">${escapeHtml(loginUrl)}</a></p>` : "") +
          `<p>Employee Number: <strong>${escapeHtml(target.employee_number)}</strong><br>` +
          `Password: <strong>${escapeHtml(password)}</strong></p>` +
          `<p>Silakan login dan segera ganti password Anda demi keamanan.</p>` +
          `<p style="color:#6b7280">— ITSR Radiant Group Duri (automated message, please do not reply)</p></div>`;

        try {
          await transport.sendMail({
            from: smtpFrom(settingsRow, Deno.env.get("MAIL_FROM_NAME")),
            to: [target.email], subject: "Kredensial Login ITSR Radiant Group Duri", text, html,
          });
        } catch (e) {
          console.error("send_credentials failed", v.value.user_id, describeSendError(e));
          return json({ error: "Gagal mengirim email. Coba lagi nanti." },
            classifySendError(e) === "permanent" ? 400 : 502, headers);
        }
        return json({ ok: true }, 200, headers);
      }

      default:
        return json({ error: "Unknown action" }, 400, headers);
    }
  } catch (e) {
    console.error("admin-users error", e instanceof Error ? e.message : e);
    return json({ error: "Internal error" }, 500, headers);
  }
}));
