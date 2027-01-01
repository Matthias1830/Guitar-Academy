import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.121.0";

const APP_ORIGIN = "https://matthias1830.github.io";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
});
const corsHeaders = {
  "Access-Control-Allow-Origin": APP_ORIGIN,
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Vary": "Origin",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "no-referrer",
};
function jsonResponse(body: unknown, status = 200, cache = "no-store") {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8", "Cache-Control": cache },
  });
}
async function fetchWithTimeout(input: string, init: RequestInit = {}, timeoutMs = 8000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try { return await fetch(input, { ...init, signal: controller.signal }); }
  finally { clearTimeout(timer); }
}
async function rateAllowed(req: Request) {
  // Only trust the edge proxy's client-IP header. X-Forwarded-For can be
  // supplied or prepended by callers and must not be used as a rate-limit identity.
  const ip = req.headers.get("cf-connecting-ip") || "unknown";
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("spotify:" + ip));
  const key = Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");
  const { data, error } = await admin.rpc("consume_api_rate_limit", {
    p_key_hash: key, p_limit: 30, p_window_seconds: 60,
  });
  if (error) throw new Error("Rate limiter unavailable.");
  return data === true;
}
let cachedToken = "";
let tokenExpiresAt = 0;
const catalogueCache = new Map<string, { expiresAt: number; body: unknown }>();
function rememberCatalogue(key: string, body: unknown) {
  catalogueCache.set(key, { expiresAt: Date.now() + 300_000, body });
  while (catalogueCache.size > 100) catalogueCache.delete(catalogueCache.keys().next().value!);
}
async function spotifyToken() {
  if (cachedToken && Date.now() < tokenExpiresAt - 60_000) return cachedToken;
  const clientId = Deno.env.get("SPOTIFY_CLIENT_ID");
  const clientSecret = Deno.env.get("SPOTIFY_CLIENT_SECRET");
  if (!clientId || !clientSecret) throw new Error("Catalogue service is not configured.");
  const credentials = btoa(clientId + ":" + clientSecret);
  const response = await fetchWithTimeout("https://accounts.spotify.com/api/token", {
    method: "POST",
    headers: { Authorization: "Basic " + credentials, "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  const payload = await response.json().catch(() => ({}));
  if (!response.ok || typeof payload.access_token !== "string" || !payload.access_token)
    throw new Error("Catalogue authentication failed.");
  cachedToken = payload.access_token;
  tokenExpiresAt = Date.now() + Math.min(Number(payload.expires_in) || 3600, 3600) * 1000;
  return cachedToken;
}
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (origin && origin !== APP_ORIGIN) return jsonResponse({ error: "Origin not allowed." }, 403);
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "GET") return jsonResponse({ error: "Method not allowed." }, 405);
  try {
    if (!(await rateAllowed(req))) return jsonResponse({ error: "Too many catalogue requests. Please wait a moment." }, 429);
    const url = new URL(req.url);
    const artistId = url.searchParams.get("artist_id");
    const query = url.searchParams.get("q");
    let endpoint: string;
    if (artistId !== null) {
      if (!/^[A-Za-z0-9]{22}$/.test(artistId)) return jsonResponse({ error: "Invalid artist identifier." }, 400);
      endpoint = "https://api.spotify.com/v1/artists/" + artistId;
    } else {
      if (query === null) return jsonResponse({ error: "Enter a song or artist to search." }, 400);
      const q = query.trim();
      if (!q || q.length > 120 || /[\u0000-\u001F\u007F]/.test(q))
        return jsonResponse({ error: "Search text must be between 1 and 120 printable characters." }, 400);
      endpoint = "https://api.spotify.com/v1/search?" + new URLSearchParams({ q, type: "track", market: "BE", limit: "8" });
    }
    const cacheKey = artistId !== null
      ? "artist:" + artistId
      : "search:" + query!.trim().toLowerCase().replace(/\\s+/g, " ");
    const cached = catalogueCache.get(cacheKey);
    if (cached && cached.expiresAt > Date.now())
      return jsonResponse(cached.body, 200, "public, max-age=300");
    if (cached) catalogueCache.delete(cacheKey);

    const token = await spotifyToken();
    const response = await fetchWithTimeout(endpoint, { headers: { Authorization: "Bearer " + token } });
    if (!response.ok) return jsonResponse({ error: "Spotify catalogue request failed. Please try again shortly." }, response.status === 429 ? 429 : 503);
    const data = await response.json().catch(() => null);
    if (!data || typeof data !== "object") return jsonResponse({ error: "Spotify returned an invalid response." }, 502);
    if (artistId !== null) {
      const genres = Array.isArray(data.genres) ? data.genres.filter((x: unknown) => typeof x === "string").slice(0, 20) : [];
      const body = { genres };
      rememberCatalogue(cacheKey, body);
      return jsonResponse(body, 200, "public, max-age=300");
    }
    const rawTracks = Array.isArray(data.tracks?.items) ? data.tracks.items : [];
    const items = rawTracks.slice(0, 8).map((track: any) => ({
      name: typeof track.name === "string" ? track.name.slice(0, 300) : "",
      artists: Array.isArray(track.artists) ? track.artists.slice(0, 8).map((artist: any) => ({
        name: typeof artist.name === "string" ? artist.name.slice(0, 200) : "",
        id: typeof artist.id === "string" && /^[A-Za-z0-9]{22}$/.test(artist.id) ? artist.id : "",
      })) : [],
      album: {
        name: typeof track.album?.name === "string" ? track.album.name.slice(0, 300) : "",
        release_date: typeof track.album?.release_date === "string" ? track.album.release_date.slice(0, 10) : "",
        images: Array.isArray(track.album?.images) ? track.album.images.slice(0, 3).map((image: any) => ({
          url: typeof image.url === "string" && image.url.startsWith("https://") ? image.url : "",
          height: Number.isFinite(image.height) ? image.height : null,
          width: Number.isFinite(image.width) ? image.width : null,
        })).filter((image: any) => image.url) : [],
      },
      external_urls: {
        spotify: typeof track.external_urls?.spotify === "string" && track.external_urls.spotify.startsWith("https://")
          ? track.external_urls.spotify : "",
      },
    }));
    const body = { tracks: { items } };
    rememberCatalogue(cacheKey, body);
    return jsonResponse(body, 200, "public, max-age=300");
  } catch {
    return jsonResponse({ error: "Catalogue service temporarily unavailable." }, 503);
  }
});