import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { Script } from "node:vm";

const html = readFileSync(new URL("../index.html", import.meta.url), "utf8");

test("all inline JavaScript parses", () => {
  const blocks = [...html.matchAll(/<script\\b[^>]*>([\\s\\S]*?)<\\/script>/gi)]
    .map((match) => match[1])
    .filter((source) => source.trim());
  assert.ok(blocks.length > 0, "expected inline application scripts");
  blocks.forEach((source, index) => new Script(source, { filename: `inline-${index + 1}.js` }));
});

test("saved song URLs reject script and non-HTTPS schemes", () => {
  const line = html.split("\n").find((value) => value.startsWith("function safeHttpsUrl(value)"));
  assert.ok(line, "safeHttpsUrl helper must exist");
  const safeHttpsUrl = new Function("URL", `${line}; return safeHttpsUrl;`)(URL);
  assert.equal(safeHttpsUrl("javascript:alert(1)"), "");
  assert.equal(safeHttpsUrl("data:text/html,<script>alert(1)</script>"), "");
  assert.equal(safeHttpsUrl("http://example.com/image.png"), "");
  assert.equal(safeHttpsUrl("/relative/path"), "");
  assert.equal(safeHttpsUrl("https://example.com/image.png"), "https://example.com/image.png");
});

test("song rendering constrains status, URLs and song action identifiers", () => {
  assert.match(html, /\['learning','play','mastered'\]\.includes\(s\.status\)/);
  assert.match(html, /cover=safeHttpsUrl\(s\.cover\)/);
  assert.match(html, /songUrl=safeHttpsUrl\(s\.link\)/);
  assert.match(html, /spotifyUrl=safeHttpsUrl\(s\.spotifyUrl\)/);
  assert.match(html, /data-song-id=/);
  assert.match(html, /data-song-action/);
  assert.doesNotMatch(html, /onclick="editSong\\\\\('/);
  assert.doesNotMatch(html, /onclick="deleteSong\\\\\('/);
});

test("external song links open without opener access", () => {
  assert.match(html, /rel="noopener noreferrer nofollow"/);
});

test("Supabase SDK is pinned to the current tested v2 release", () => {
  assert.match(html, /@supabase\\/supabase-js@2\\.121\\.0/);
  assert.doesNotMatch(html, /@supabase\\/supabase-js@2\\.57\\.4/);
});

test("frontend contains no Supabase service-role or secret API key", () => {
  assert.doesNotMatch(html, /service_role/i);
  assert.doesNotMatch(html, /sb_secret_[A-Za-z0-9_-]+/);
});

test("visible deployment version is incremented", () => {
  assert.match(html, /Testing build · Version 35/);
});
