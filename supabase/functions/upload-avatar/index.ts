import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.121.0";

const APP_ORIGIN = "https://matthias1830.github.io";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const corsHeaders = {
  "Access-Control-Allow-Origin": APP_ORIGIN,
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
  "Cache-Control": "no-store",
};
function respond(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status, headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}
function identifyImage(bytes: Uint8Array): string | null {
  if (bytes.length >= 8 && bytes[0]===0x89 && bytes[1]===0x50 && bytes[2]===0x4e && bytes[3]===0x47 &&
      bytes[4]===0x0d && bytes[5]===0x0a && bytes[6]===0x1a && bytes[7]===0x0a) return "image/png";
  if (bytes.length >= 3 && bytes[0]===0xff && bytes[1]===0xd8 && bytes[2]===0xff) return "image/jpeg";
  if (bytes.length >= 6) {
    const sig = new TextDecoder().decode(bytes.slice(0,6));
    if (sig==="GIF87a" || sig==="GIF89a") return "image/gif";
  }
  if (bytes.length >= 12 && new TextDecoder().decode(bytes.slice(0,4))==="RIFF" &&
      new TextDecoder().decode(bytes.slice(8,12))==="WEBP") return "image/webp";
  return null;
}
async function rateAllowed(userId: string) {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("avatar:" + userId));
  const key = Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");
  const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  const { data, error } = await admin.rpc("consume_api_rate_limit", {
    p_key_hash: key, p_limit: 10, p_window_seconds: 3600,
  });
  if (error) throw new Error("Upload rate limiter unavailable.");
  return data === true;
}
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (origin !== APP_ORIGIN) return respond({ error: "Origin not allowed." }, 403);
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return respond({ error: "Method not allowed." }, 405);
  try {
    const authorization = req.headers.get("authorization") || "";
    const token = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token || !ANON_KEY || !SERVICE_ROLE_KEY) return respond({ error: "Authentication required." }, 401);
    const authClient = createClient(SUPABASE_URL, ANON_KEY, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
    const { data: userData, error: authError } = await authClient.auth.getUser(token);
    const user = userData?.user;
    if (authError || !user) return respond({ error: "Your session is invalid or expired." }, 401);
    if (!(await rateAllowed(user.id))) return respond({ error: "Upload limit reached. Try again later." }, 429);
    const contentType = req.headers.get("content-type") || "";
    const contentLength = req.headers.get("content-length");
    if (!contentType.toLowerCase().startsWith("multipart/form-data;")) return respond({ error: "Use a multipart image upload." }, 415);
    if (contentLength && (!/^\d+$/.test(contentLength) || Number(contentLength) > 5 * 1024 * 1024 + 65536))
      return respond({ error: "Images must be smaller than 5 MB." }, 413);
    const form = await req.formData();
    const file = form.get("avatar");
    if (!(file instanceof File)) return respond({ error: "Choose an image to upload." }, 400);
    if (file.size < 1 || file.size > 5 * 1024 * 1024) return respond({ error: "Images must be smaller than 5 MB." }, 413);
    const allowed = new Set(["image/jpeg", "image/png", "image/webp", "image/gif"]);
    if (!allowed.has(file.type)) return respond({ error: "Choose a JPEG, PNG, WebP or GIF image." }, 415);
    const bytes = new Uint8Array(await file.arrayBuffer());
    const detected = identifyImage(bytes);
    if (!detected || detected !== file.type) return respond({ error: "The file contents do not match the selected image type." }, 415);
    const extension = ({ "image/jpeg":"jpg", "image/png":"png", "image/webp":"webp", "image/gif":"gif" } as Record<string,string>)[detected];
    const path = user.id + "/" + Date.now() + "." + extension;
    const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
    const { data: oldProfile } = await admin.from("profiles").select("avatar_path").eq("id", user.id).maybeSingle();
    const { error: uploadError } = await admin.storage.from("avatars").upload(path, bytes, {
      contentType: detected, cacheControl: "3600", upsert: false,
    });
    if (uploadError) return respond({ error: "The image could not be stored. Please try again." }, 502);
    const { error: profileError } = await admin.from("profiles").update({ avatar_path: path }).eq("id", user.id);
    if (profileError) {
      await admin.storage.from("avatars").remove([path]);
      return respond({ error: "The image was uploaded but the profile could not be updated." }, 502);
    }
    if (oldProfile?.avatar_path && oldProfile.avatar_path !== path) {
      await admin.storage.from("avatars").remove([oldProfile.avatar_path]);
    }
    return respond({ path });
  } catch {
    return respond({ error: "Avatar upload temporarily unavailable." }, 503);
  }
});