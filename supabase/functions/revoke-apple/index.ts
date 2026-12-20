// When someone deletes an account they made with Sign in with Apple, Apple wants the app's
// access to their Apple ID taken away too. The app asks Apple once more for a short-lived
// code, sends it here, and this function swaps it for a token and revokes that token.
// The key stays on the server: APPLE_SIGNIN_KEY (a .p8 with Sign in with Apple) and its
// APPLE_SIGNIN_KEY_ID, with the team from APNS_TEAM_ID.
import { createClient } from "npm:@supabase/supabase-js@2";

const env = (name: string) => Deno.env.get(name) ?? "";
const clientID = "com.danielfernandezrajal.gymswift";
const apple = "https://appleid.apple.com";

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
const json = (value: unknown) => base64url(new TextEncoder().encode(JSON.stringify(value)));
const answer = (body: unknown, status = 200) => Response.json(body, { status });
const configured = () => !!(env("APPLE_SIGNIN_KEY") && env("APPLE_SIGNIN_KEY_ID") && env("APNS_TEAM_ID"));

// Apple's "client secret" is a token signed with the key, valid for a few minutes.
async function clientSecret() {
  const pem = env("APPLE_SIGNIN_KEY").replace(/-----[^-]+-----/g, "").replace(/\\n|\s/g, "");
  const key = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${json({ alg: "ES256", kid: env("APPLE_SIGNIN_KEY_ID") })}.${json({
    iss: env("APNS_TEAM_ID"), iat: now, exp: now + 300, aud: apple, sub: clientID,
  })}`;
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned));
  return `${unsigned}.${base64url(new Uint8Array(signature))}`;
}

async function post(path: string, fields: Record<string, string>) {
  const response = await fetch(`${apple}${path}`, {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams(fields),
  });
  return { ok: response.ok, body: await response.json().catch(() => ({})) as Record<string, string> };
}

Deno.serve(async (request) => {
  const input = await request.json().catch(() => ({})) as Record<string, unknown>;

  // A check that the key works, without anyone's data: Apple answers "invalid_grant" to a
  // made-up code only when it accepts the signed secret.
  if (input.check === true) {
    if (!configured()) return answer({ configured: false });
    const trial = await post("/auth/token", {
      client_id: clientID, client_secret: await clientSecret(), code: "check", grant_type: "authorization_code",
    });
    return answer({ configured: true, apple_accepts_key: trial.body.error === "invalid_grant", apple: trial.body.error });
  }

  const db = createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY"), {
    global: { headers: { Authorization: request.headers.get("authorization") ?? "" } },
  });
  const { data } = await db.auth.getUser();
  const user = data.user;
  if (!user) return answer({ error: "not_signed_in" }, 401);
  const identity = user.identities?.find((i) => i.provider === "apple");
  if (!identity) return answer({ revoked: false, reason: "not_apple" });
  if (!configured()) return answer({ revoked: false, reason: "not_configured" });

  const code = typeof input.authorization_code === "string" ? input.authorization_code : "";
  if (!code) return answer({ error: "missing_code" }, 400);

  const secret = await clientSecret();
  const tokens = await post("/auth/token", {
    client_id: clientID, client_secret: secret, code, grant_type: "authorization_code",
  });
  if (!tokens.ok) {
    console.error("Apple token", tokens.body.error);
    return answer({ error: "apple_refused", apple: tokens.body.error }, 502);
  }

  // Only the Apple ID behind this account may be revoked through it.
  const claims = JSON.parse(atob((tokens.body.id_token ?? "..").split(".")[1].replaceAll("-", "+").replaceAll("_", "/")) || "{}");
  const appleUser = (identity.identity_data?.sub as string | undefined) ?? identity.id;
  if (claims.sub !== appleUser) return answer({ error: "other_apple_id" }, 403);

  const token = tokens.body.refresh_token ?? tokens.body.access_token;
  const revoked = await post("/auth/revoke", {
    client_id: clientID, client_secret: secret, token,
    token_type_hint: tokens.body.refresh_token ? "refresh_token" : "access_token",
  });
  if (!revoked.ok) {
    console.error("Apple revoke", revoked.body.error);
    return answer({ error: "apple_refused", apple: revoked.body.error }, 502);
  }
  return answer({ revoked: true });
});
