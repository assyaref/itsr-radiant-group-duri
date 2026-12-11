// Shared SMTP transport built from public.app_settings + the Vault-held SMTP
// password. Used by send-notifications and admin-users so both mail paths
// configure the server identically (no hard-coded host or credentials).
import nodemailer from "npm:nodemailer@6.9.16";

export interface SmtpSettingsRow {
  smtp_host: string | null;
  smtp_port: number | null;
  smtp_secure: boolean | null;
  smtp_username: string | null;
  smtp_sender_name: string | null;
  smtp_sender_email: string | null;
}

/** Null when the SMTP settings are incomplete (nothing is sent then). */
export function smtpTransport(row: SmtpSettingsRow | null, password: string | null) {
  if (!row?.smtp_host || !row.smtp_port || !row.smtp_username || !password) return null;
  return nodemailer.createTransport({
    host: row.smtp_host, port: row.smtp_port, secure: row.smtp_secure ?? false,
    auth: { user: row.smtp_username, pass: password },
    // Without explicit timeouts a stalled greeting/relay hangs until the
    // Edge Function gateway kills the request, which the client sees as a
    // status-0 failure with no error detail. Fail fast instead so the real
    // SMTP error can be reported (and retried) by the caller.
    connectionTimeout: 10_000,
    greetingTimeout: 10_000,
    socketTimeout: 25_000,
    // The envelope sender must be the authenticated mailbox itself. With
    // `secure: false` on port 587 the server does STARTTLS, but some Zimbra
    // setups then reject/queue mail whose MAIL FROM differs from the login
    // or whose From is a bare display-name address.
    envelope: { from: row.smtp_sender_email ?? row.smtp_username },
  });
}

/**
 * Sends one message and returns the nodemailer info. Throws when the server
 * rejected every recipient or the SMTP conversation failed — "accepted by
 * the submission server" alone is not treated as delivered. Callers surface
 * the described error so a silent quarantine/reject is visible.
 */
export async function sendMailChecked(
  transport: ReturnType<typeof smtpTransport>,
  mail: Parameters<NonNullable<typeof transport>["sendMail"]>[0],
): Promise<{ response: string; messageId: string }> {
  if (!transport) throw new Error("SMTP transport not configured");
  const info = await transport.sendMail(mail);
  const rejected = (info.rejected ?? []) as string[];
  if (rejected.length) {
    const err = new Error(`SMTP rejected recipient(s): ${rejected.join(", ")}`) as Error & { responseCode?: number };
    err.responseCode = 550;
    throw err;
  }
  return { response: String(info.response ?? ""), messageId: String(info.messageId ?? "") };
}

export function smtpFrom(row: SmtpSettingsRow | null, fallbackName?: string | null): string {
  const name = row?.smtp_sender_name ?? fallbackName ?? "ITSR Radiant Group Duri";
  const address = row?.smtp_sender_email ?? row?.smtp_username ?? "";
  return `"${name}" <${address}>`;
}
