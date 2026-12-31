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

async function readBodyWithinLimit(req: Request, maxBytes: number): Promise<Uint8Array> {
  if (!req.body) throw new Error("Missing request body.");
  const reader = req.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxBytes) {
        await reader.cancel();
        throw new Error("Request body exceeds the upload limit.");
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const output = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    output.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return output;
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

function joinBytes(parts: Uint8Array[]): Uint8Array {
  const size = parts.reduce((sum, part) => sum + part.length, 0);
  const output = new Uint8Array(size);
  let offset = 0;
  for (const part of parts) { output.set(part, offset); offset += part.length; }
  return output;
}
function stripJpegMetadata(bytes: Uint8Array): Uint8Array {
  const parts: Uint8Array[] = [bytes.slice(0, 2)];
  let offset = 2;
  while (offset < bytes.length) {
    if (bytes[offset] !== 0xff) return bytes;
    const markerStart = offset;
    while (offset < bytes.length && bytes[offset] === 0xff) offset++;
    if (offset >= bytes.length) return bytes;
    const marker = bytes[offset++];
    if (marker === 0xda || marker === 0xd9) {
      parts.push(bytes.slice(markerStart));
      return joinBytes(parts);
    }
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) {
      parts.push(bytes.slice(markerStart, offset));
      continue;
    }
    if (offset + 2 > bytes.length) return bytes;
    const length = (bytes[offset] << 8) | bytes[offset + 1];
    if (length < 2 || offset + length > bytes.length) return bytes;
    const end = offset + length;
    if (marker !== 0xe1 && marker !== 0xed && marker !== 0xfe) parts.push(bytes.slice(markerStart, end));
    offset = end;
  }
  return bytes;
}
function stripPngMetadata(bytes: Uint8Array): Uint8Array {
  const parts: Uint8Array[] = [bytes.slice(0, 8)];
  const decoder = new TextDecoder();
  let offset = 8;
  let foundEnd = false;
  while (offset + 12 <= bytes.length) {
    const length = new DataView(bytes.buffer, bytes.byteOffset + offset, 4).getUint32(0, false);
    const end = offset + 12 + length;
    if (end > bytes.length) return bytes;
    const type = decoder.decode(bytes.slice(offset + 4, offset + 8));
    if (!["eXIf", "tEXt", "zTXt", "iTXt", "tIME"].includes(type)) parts.push(bytes.slice(offset, end));
    offset = end;
    if (type === "IEND") { foundEnd = true; break; }
  }
  if (!foundEnd) return bytes;
  if (offset < bytes.length) parts.push(bytes.slice(offset));
  return joinBytes(parts);
}
function stripWebpMetadata(bytes: Uint8Array): Uint8Array {
  const decoder = new TextDecoder();
  const parts: Uint8Array[] = [bytes.slice(0, 12)];
  let offset = 12;
  while (offset + 8 <= bytes.length) {
    const type = decoder.decode(bytes.slice(offset, offset + 4));
    const length = new DataView(bytes.buffer, bytes.byteOffset + offset + 4, 4).getUint32(0, true);
    const end = offset + 8 + length + (length & 1);
    if (end > bytes.length) return bytes;
    if (type !== "EXIF" && type !== "XMP ") {
      const chunk = bytes.slice(offset, end);
      if (type === "VP8X" && length >= 10) chunk[8] &= ~0x0c;
      parts.push(chunk);
    }
    offset = end;
  }
  if (offset !== bytes.length) return bytes;
  const output = joinBytes(parts);
  new DataView(output.buffer, output.byteOffset + 4, 4).setUint32(0, output.length - 8, true);
  return output;
}
function consumeGifSubBlocks(bytes: Uint8Array, start: number): number {
  let offset = start;
  while (offset < bytes.length) {
    const size = bytes[offset++];
    if (size === 0) return offset;
    offset += size;
    if (offset > bytes.length) return -1;
  }
  return -1;
}
function stripGifComments(bytes: Uint8Array): Uint8Array {
  let offset = 13;
  const packed = bytes[10];
  if (packed & 0x80) offset += 3 * (1 << ((packed & 0x07) + 1));
  if (offset > bytes.length) return bytes;
  const parts: Uint8Array[] = [bytes.slice(0, offset)];
  while (offset < bytes.length) {
    const start = offset;
    const marker = bytes[offset++];
    if (marker === 0x3b) { parts.push(bytes.slice(start)); return joinBytes(parts); }
    if (marker === 0x21) {
      if (offset >= bytes.length) return bytes;
      const label = bytes[offset++];
      const end = consumeGifSubBlocks(bytes, offset);
      if (end < 0) return bytes;
      if (label !== 0xfe) parts.push(bytes.slice(start, end));
      offset = end;
      continue;
    }
    if (marker === 0x2c) {
      if (offset + 9 > bytes.length) return bytes;
      const imagePacked = bytes[offset + 8];
      offset += 9;
      if (imagePacked & 0x80) offset += 3 * (1 << ((imagePacked & 0x07) + 1));
      if (offset >= bytes.length) return bytes;
      offset++;
      const end = consumeGifSubBlocks(bytes, offset);
      if (end < 0) return bytes;
      parts.push(bytes.slice(start, end));
      offset = end;
      continue;
    }
    return bytes;
  }
  return bytes;
}

function isSafeOwnedAvatarPath(path: unknown, userId: string): path is string {
  if (typeof path !== "string" || path.length > 256) return false;
  const prefix = userId + "/";
  if (!path.startsWith(prefix)) return false;
  const filename = path.slice(prefix.length);
  return /^[A-Za-z0-9][A-Za-z0-9._-]{0,180}\.(?:jpg|jpeg|png|webp|gif)$/i.test(filename)
    && !filename.includes("..");
}

function getImageDimensions(bytes: Uint8Array, mime: string): { width: number; height: number } | null {
  const decoder = new TextDecoder();
  if (mime === "image/png" && bytes.length >= 24 && decoder.decode(bytes.slice(12, 16)) === "IHDR") {
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    return { width: view.getUint32(16, false), height: view.getUint32(20, false) };
  }
  if (mime === "image/gif" && bytes.length >= 10) {
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    return { width: view.getUint16(6, true), height: view.getUint16(8, true) };
  }
  if (mime === "image/jpeg") {
    let offset = 2;
    while (offset + 4 < bytes.length) {
      if (bytes[offset] !== 0xff) return null;
      while (offset < bytes.length && bytes[offset] === 0xff) offset++;
      if (offset >= bytes.length) return null;
      const marker = bytes[offset++];
      if (marker === 0xda || marker === 0xd9) break;
      if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) continue;
      if (offset + 2 > bytes.length) return null;
      const length = (bytes[offset] << 8) | bytes[offset + 1];
      if (length < 2 || offset + length > bytes.length) return null;
      if ((marker >= 0xc0 && marker <= 0xcf) && ![0xc4,0xc8,0xcc].includes(marker)) {
        if (length < 7) return null;
        return {
          height: (bytes[offset + 3] << 8) | bytes[offset + 4],
          width: (bytes[offset + 5] << 8) | bytes[offset + 6],
        };
      }
      offset += length;
    }
    return null;
  }
  if (mime === "image/webp" && bytes.length >= 30 && decoder.decode(bytes.slice(0,4)) === "RIFF") {
    let offset = 12;
    while (offset + 8 <= bytes.length) {
      const type = decoder.decode(bytes.slice(offset, offset + 4));
      const length = new DataView(bytes.buffer, bytes.byteOffset + offset + 4, 4).getUint32(0, true);
      const data = offset + 8;
      if (data + length > bytes.length) return null;
      if (type === "VP8X" && length >= 10) {
        return {
          width: 1 + bytes[data + 4] + (bytes[data + 5] << 8) + (bytes[data + 6] << 16),
          height: 1 + bytes[data + 7] + (bytes[data + 8] << 8) + (bytes[data + 9] << 16),
        };
      }
      if (type === "VP8L" && length >= 5 && bytes[data] === 0x2f) {
        const bits = (bytes[data + 1] | (bytes[data + 2] << 8) | (bytes[data + 3] << 16) | (bytes[data + 4] << 24)) >>> 0;
        return { width: (bits & 0x3fff) + 1, height: ((bits >>> 14) & 0x3fff) + 1 };
      }
      if (type === "VP8 " && length >= 10 && bytes[data + 3] === 0x9d && bytes[data + 4] === 0x01 && bytes[data + 5] === 0x2a) {
        return {
          width: ((bytes[data + 6] | (bytes[data + 7] << 8)) & 0x3fff),
          height: ((bytes[data + 8] | (bytes[data + 9] << 8)) & 0x3fff),
        };
      }
      offset = data + length + (length & 1);
    }
  }
  return null;
}

function stripImageMetadata(bytes: Uint8Array, mime: string): Uint8Array {
  if (mime === "image/jpeg") return stripJpegMetadata(bytes);
  if (mime === "image/png") return stripPngMetadata(bytes);
  if (mime === "image/webp") return stripWebpMetadata(bytes);
  if (mime === "image/gif") return stripGifComments(bytes);
  return bytes;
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
      global: { headers: { Authorization: "Bearer " + token } },
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
    const { data: userData, error: authError } = await authClient.auth.getUser(token);
    const user = userData?.user;
    if (authError || !user) return respond({ error: "Your session is invalid or expired." }, 401);
    const { data: mfaRequired, error: mfaError } = await authClient.rpc("user_mfa_required");
    if (mfaError) return respond({ error: "Could not verify account security requirements." }, 503);
    if (mfaRequired) {
      try {
        const payloadPart = token.split(".")[1];
        const normalized = payloadPart.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(payloadPart.length / 4) * 4, "=");
        const claims = JSON.parse(atob(normalized));
        if (claims.aal !== "aal2") return respond({ error: "Complete two-factor verification before uploading an avatar." }, 403);
      } catch {
        return respond({ error: "Could not verify the session assurance level." }, 401);
      }
    }
    if (!(await rateAllowed(user.id))) return respond({ error: "Upload limit reached. Try again later." }, 429);
    const contentType = req.headers.get("content-type") || "";
    const contentLength = req.headers.get("content-length");
    if (!contentType.toLowerCase().startsWith("multipart/form-data;")) return respond({ error: "Use a multipart image upload." }, 415);
    if (contentLength && (!/^\d+$/.test(contentLength) || Number(contentLength) > 5 * 1024 * 1024 + 65536))
      return respond({ error: "Images must be smaller than 5 MB." }, 413);
    const boundedBody = await readBodyWithinLimit(req, 5 * 1024 * 1024 + 65536);
    const boundedRequest = new Request(req.url, { method: "POST", headers: req.headers, body: boundedBody });
    const form = await boundedRequest.formData();
    const file = form.get("avatar");
    if (!(file instanceof File)) return respond({ error: "Choose an image to upload." }, 400);
    if (file.size < 1 || file.size > 5 * 1024 * 1024) return respond({ error: "Images must be smaller than 5 MB." }, 413);
    const allowed = new Set(["image/jpeg", "image/png", "image/webp", "image/gif"]);
    if (!allowed.has(file.type)) return respond({ error: "Choose a JPEG, PNG, WebP or GIF image." }, 415);
    const bytes = new Uint8Array(await file.arrayBuffer());
    const detected = identifyImage(bytes);
    if (!detected || detected !== file.type) return respond({ error: "The file contents do not match the selected image type." }, 415);
    const dimensions = getImageDimensions(bytes, detected);
    if (!dimensions || dimensions.width < 1 || dimensions.height < 1 || dimensions.width > 4096 || dimensions.height > 4096 || dimensions.width * dimensions.height > 16000000)
      return respond({ error: "Images must have valid dimensions no larger than 4096 by 4096 pixels." }, 413);
    const safeImageBytes = stripImageMetadata(bytes, detected);
    const extension = ({ "image/jpeg":"jpg", "image/png":"png", "image/webp":"webp", "image/gif":"gif" } as Record<string,string>)[detected];
    const path = user.id + "/" + Date.now() + "." + extension;
    const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
    const { data: oldProfile } = await admin.from("profiles").select("avatar_path").eq("id", user.id).maybeSingle();
    const { error: uploadError } = await admin.storage.from("avatars").upload(path, safeImageBytes, {
      contentType: detected, cacheControl: "3600", upsert: false,
    });
    if (uploadError) return respond({ error: "The image could not be stored. Please try again." }, 502);
    const { error: profileError } = await admin.from("profiles").update({ avatar_path: path }).eq("id", user.id);
    if (profileError) {
      await admin.storage.from("avatars").remove([path]);
      return respond({ error: "The image was uploaded but the profile could not be updated." }, 502);
    }
    if (oldProfile?.avatar_path !== path && isSafeOwnedAvatarPath(oldProfile?.avatar_path, user.id)) {
      await admin.storage.from("avatars").remove([oldProfile.avatar_path]);
    }
    return respond({ path });
  } catch {
    return respond({ error: "Avatar upload temporarily unavailable." }, 503);
  }
});