// Pure notification rules: who receives which email for which ticket event.
// No I/O here so it can be unit-tested. Addresses come ONLY from the database
// (profiles + app_settings) — nothing is invented or hard-coded.
import { EMAIL_RE, escapeHtml } from "./http.ts";

export type EventType = "ticket_created" | "ticket_assigned" | "status_changed" | "comment_added";

export interface Person { id: string; full_name: string; email: string; is_active?: boolean }
export interface TicketInfo {
  id: string; ticket_number: string; subject: string; description: string;
  category: string; priority: string; status: string; resolution: string | null;
  reporter: Person; assignee: Person | null;
}
export interface Settings {
  it_support_group_email: string | null;
  manager_email: string | null;
  app_base_url: string | null;
}
export interface EventContext {
  event: EventType;
  payload: Record<string, unknown>;
  ticket: TicketInfo;
  actor: Person | null;
  comment: { content: string } | null;
  activeItStaff: Person[];
  /** Files sent with this event (chat message or new report). Images with a
   *  `cid` are shown inline in the HTML body; the rest are listed by name. */
  files?: EmailFile[];
}
export interface EmailFile { file_name: string; mime_type: string; cid: string | null }
export interface Email { to: string[]; cc: string[]; subject: string; text: string; html: string }

const STATUS_LABEL: Record<string, string> = {
  open: "Open", assigned: "Assigned", in_progress: "In Progress", pending_user: "Waiting for you",
  resolved: "Resolved", closed: "Closed", reopened: "Reopened",
};
export const statusLabel = (s: string) => STATUS_LABEL[s] ?? s;

function clean(list: (string | null | undefined)[]): string[] {
  const seen = new Set<string>();
  const out: string[] = [];
  for (const raw of list) {
    const e = (raw ?? "").trim().toLowerCase();
    if (e && EMAIL_RE.test(e) && !seen.has(e)) { seen.add(e); out.push(e); }
  }
  return out;
}

/** Returns null when there is nobody to notify. */
export function buildEmail(ctx: EventContext, settings: Settings): Email | null {
  const { ticket: t, actor } = ctx;
  const group = settings.it_support_group_email;
  const manager = settings.manager_email;
  let to: string[] = [];
  let headline = "";

  switch (ctx.event) {
    case "ticket_created": {
      const staff = ctx.activeItStaff.map((p) => p.email);
      to = clean(staff.length ? staff : [group]);
      headline = `New ticket from ${t.reporter.full_name}`;
      break;
    }
    case "ticket_assigned": {
      to = clean([t.assignee?.email]);
      headline = `Ticket assigned to ${t.assignee?.full_name ?? "IT Support"}`;
      break;
    }
    case "status_changed": {
      to = clean([t.reporter.email]);
      const from = statusLabel(String(ctx.payload.old_status ?? ""));
      const toS = statusLabel(String(ctx.payload.new_status ?? t.status));
      headline = `Status changed: ${from} → ${toS}`;
      break;
    }
    case "comment_added": {
      const byReporter = actor?.id === t.reporter.id;
      to = byReporter ? clean([t.assignee?.email ?? group]) : clean([t.reporter.email]);
      const who = actor?.full_name ?? "a user";
      const files = ctx.files ?? [];
      headline = ctx.comment || files.length === 0
        ? `New comment from ${who}`
        : files.every((f) => f.mime_type.startsWith("image/"))
        ? `New image from ${who}`
        : `New attachment from ${who}`;
      break;
    }
  }

  // Never email the person who performed the action about their own action
  // (except a new-ticket confirmation, which goes to IT, not the reporter).
  if (actor?.email) to = to.filter((e) => e !== actor.email.toLowerCase());

  const cc = clean([group, manager]).filter((e) => !to.includes(e));
  if (to.length === 0 && cc.length === 0) return null;
  if (to.length === 0) { to = [cc.shift()!]; }

  const subject = `[${t.ticket_number}] ${headline}: ${t.subject}`.slice(0, 250);
  const link = settings.app_base_url
    ? `${settings.app_base_url.replace(/\/+$/, "")}/#/tickets/${t.id}`
    : null;

  const files = ctx.files ?? [];
  const images = files.filter((f) => f.cid && f.mime_type.startsWith("image/"));
  const docFiles = files.filter((f) => !(f.cid && f.mime_type.startsWith("image/")));

  const infoRows: Array<[string, string]> = [
    ["No. Tiket", t.ticket_number],
    ["Judul", t.subject],
    ["Status", statusLabel(t.status)],
    ["Prioritas", t.priority],
    ["Kategori", t.category],
    ["Pelapor", t.reporter.full_name],
    ["Ditangani oleh", t.assignee?.full_name ?? "Unassigned"],
  ];

  const lines = [
    headline,
    "",
    ...infoRows.map(([label, value]) =>
      label === "No. Tiket" ? `No. Tiket:    ${value}` : `${label}: ${value}`
    ),
  ];
  if (ctx.event === "ticket_created") lines.push("", "Deskripsi Masalah:", t.description);
  if (ctx.comment) lines.push("", "Komentar:", ctx.comment.content);
  if (files.length) {
    lines.push("", "Lampiran:", ...files.map((f) => `- ${f.file_name}`));
  }
  if (t.status === "resolved" && t.resolution) lines.push("", "Penyelesaian:", t.resolution);
  if (link) lines.push("", `Buka tiket: ${link}`);
  lines.push(
    "",
    "— ITSR Radiant Group Duri (automated message, please do not reply)",
    "Sistem developed by Assyaref.dev",
  );
  const text = lines.join("\n");

  // Boxed, table-based HTML (the layout email clients render consistently):
  // header, ticket info, description/comment, inline image previews, CTA.
  const escBr = (s: string) => escapeHtml(s).replace(/\n/g, "<br>");
  const sectionTitle = (label: string) =>
    `<div style="font-size:12px;font-weight:700;letter-spacing:0.06em;text-transform:uppercase;color:#2563eb;margin:22px 0 8px">${label}</div>`;
  const infoHtml = infoRows.map(([label, value]) =>
    `<tr>` +
    `<td style="width:130px;padding:8px 12px;background-color:#f8fafc;border:1px solid #e2e8f0;font-size:13px;color:#64748b;vertical-align:top">${escapeHtml(label)}</td>` +
    `<td style="padding:8px 12px;border:1px solid #e2e8f0;font-size:14px;font-weight:600;color:#1f2937">${escapeHtml(value)}</td>` +
    `</tr>`
  ).join("");
  const descriptionHtml = ctx.event === "ticket_created"
    ? sectionTitle("Deskripsi Masalah") +
      `<div style="padding:14px 16px;background-color:#f8fafc;border:1px solid #e2e8f0;border-radius:8px;font-size:14px;line-height:1.6;color:#374151">${escBr(t.description)}</div>`
    : "";
  const commentHtml = ctx.comment
    ? sectionTitle("Komentar") +
      `<div style="padding:14px 16px;background-color:#eff6ff;border:1px solid #e2e8f0;border-left:4px solid #2563eb;border-radius:8px;font-size:14px;line-height:1.6;color:#1f2937">${escBr(ctx.comment.content)}</div>`
    : "";
  // Chat/report images: inline preview directly under the comment (or the
  // description for a new report), not buried after the whole message text.
  const imageHtml = images.length
    ? sectionTitle("Gambar Lampiran") + images.map((f) =>
        `<div style="margin:0 0 14px">` +
        `<img src="cid:${escapeHtml(f.cid!)}" alt="${escapeHtml(f.file_name)}" width="560" ` +
        `style="display:block;width:100%;max-width:560px;height:auto;border:1px solid #e5e7eb;border-radius:8px">` +
        `<div style="font-size:12px;color:#6b7280;margin-top:6px">${escapeHtml(f.file_name)}</div></div>`
      ).join("")
    : "";
  const docsHtml = docFiles.length
    ? sectionTitle("Lampiran") +
      `<div style="padding:12px 16px;border:1px solid #e2e8f0;border-radius:8px;font-size:14px;color:#374151">` +
      docFiles.map((f) => `<div style="margin:3px 0">📎 ${escapeHtml(f.file_name)}</div>`).join("") +
      `</div>`
    : "";
  const resolutionHtml = t.status === "resolved" && t.resolution
    ? sectionTitle("Penyelesaian") +
      `<div style="padding:14px 16px;background-color:#f0fdf4;border:1px solid #e2e8f0;border-left:4px solid #16a34a;border-radius:8px;font-size:14px;line-height:1.6;color:#1f2937">${escBr(t.resolution)}</div>`
    : "";
  const ctaHtml = link
    ? `<div style="text-align:center;margin:26px 0 4px">` +
      `<a href="${escapeHtml(link)}" style="display:inline-block;background-color:#2563eb;color:#ffffff;text-decoration:none;font-size:14px;font-weight:700;padding:12px 28px;border-radius:8px">Buka Tiket</a>` +
      `</div>`
    : "";
  const html =
    `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#eef2f7;padding:24px 12px">` +
    `<tr><td align="center">` +
    `<table role="presentation" width="600" cellpadding="0" cellspacing="0" style="width:100%;max-width:600px;background-color:#ffffff;border:1px solid #e2e8f0;border-radius:12px;overflow:hidden;font-family:Arial,sans-serif">` +
    // Header
    `<tr><td style="background-color:#123a5f;padding:18px 24px">` +
    `<div style="font-size:16px;font-weight:700;color:#ffffff">ITSR Radiant Group Duri</div>` +
    `<div style="font-size:12px;color:#bfdbfe;margin-top:2px">Sistem Informasi IT Support</div>` +
    `</td></tr>` +
    // Body
    `<tr><td style="padding:24px">` +
    `<div style="font-size:18px;font-weight:700;line-height:1.4;color:#111827">${escapeHtml(headline)}</div>` +
    sectionTitle("Informasi Tiket") +
    `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-collapse:collapse">${infoHtml}</table>` +
    descriptionHtml +
    commentHtml +
    imageHtml +
    docsHtml +
    resolutionHtml +
    ctaHtml +
    `</td></tr>` +
    // Footer
    `<tr><td style="padding:16px 24px;border-top:1px solid #e2e8f0;background-color:#f8fafc;text-align:center">` +
    `<div style="font-size:12px;color:#94a3b8">Email otomatis dari ITSR Radiant Group Duri — mohon tidak membalas email ini.</div>` +
    `<div style="font-size:12px;color:#94a3b8;margin-top:4px">Sistem developed by ` +
    `<a href="https://api.whatsapp.com/send?phone=6282167472765&amp;text=Haii%20..%F0%9F%91%8B" style="color:#2563eb;text-decoration:none">Assyaref.dev</a></div>` +
    `</td></tr>` +
    `</table>` +
    `</td></tr></table>`;

  return { to, cc, subject, text, html };
}
