// Sends the notifications that are due to Apple. The database calls it every minute while
// something is waiting, and proves who it is with a secret only the database knows.
import { createClient } from "npm:@supabase/supabase-js@2";

const env = (name: string) => Deno.env.get(name) ?? "";
const topic = "com.danielfernandezrajal.gymswift";

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
const json = (value: unknown) => base64url(new TextEncoder().encode(JSON.stringify(value)));

// Apple wants the same token reused for 20 to 60 minutes.
let cached = { token: "", at: 0 };
async function appleToken() {
  const now = Math.floor(Date.now() / 1000);
  if (now - cached.at < 40 * 60) return cached.token;
  const pem = env("APNS_PRIVATE_KEY").replace(/-----[^-]+-----/g, "").replace(/\\n|\s/g, "");
  const key = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const unsigned = `${json({ alg: "ES256", kid: env("APNS_KEY_ID") })}.${json({ iss: env("APNS_TEAM_ID"), iat: now })}`;
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned));
  cached = { token: `${unsigned}.${base64url(new Uint8Array(signature))}`, at: now };
  return cached.token;
}

Deno.serve(async (request) => {
  const secret = request.headers.get("x-sender-secret") ?? "";
  if (!secret) return new Response("forbidden", { status: 403 });
  // Before claiming anything, so nothing is lost while the key is missing.
  if (!env("APNS_PRIVATE_KEY") || !env("APNS_KEY_ID") || !env("APNS_TEAM_ID")) {
    return new Response("APNs key not configured", { status: 503 });
  }
  const bearer = await appleToken();
  const db = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"));
  const { data, error } = await db.rpc("claim_notifications", { p_secret: secret });
  if (error) return new Response(error.code, { status: error.code === "42501" ? 403 : 500 });

  const results = await Promise.all((data ?? []).map(async (n: Record<string, string | boolean>) => {
    try {
      const host = n.sandbox ? "api.sandbox.push.apple.com" : "api.push.apple.com";
      const response = await fetch(`https://${host}/3/device/${n.token}`, {
        method: "POST",
        headers: { authorization: `bearer ${bearer}`, "apns-topic": topic, "apns-push-type": "alert", "apns-priority": "10" },
        body: JSON.stringify({
          aps: { alert: { title: n.title, body: n.body }, sound: "default", "thread-id": n.challenge_id },
          kind: n.kind,
        }),
      });
      if (response.ok) return true;
      const reason = (await response.json().catch(() => ({}))).reason;
      console.error("APNs", response.status, reason);
      if (response.status === 410 || reason === "BadDeviceToken") {
        await db.rpc("drop_push_token", { p_secret: secret, p_token: n.token });
      }
    } catch (error) {
      console.error("APNs", error);
    }
    return false;
  }));
  return Response.json({ sent: results.filter(Boolean).length, failed: results.filter((ok) => !ok).length });
});
