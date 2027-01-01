import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { Script } from "node:vm";

const html = readFileSync(new URL("../index.html", import.meta.url), "utf8");
const academy = readFileSync(new URL("../academy.js", import.meta.url), "utf8");
const app = html + "\n" + academy;
const spotify = readFileSync(new URL("../supabase/functions/spotify-catalogue/index.ts", import.meta.url), "utf8");
const avatar = readFileSync(new URL("../supabase/functions/upload-avatar/index.ts", import.meta.url), "utf8");
const supabaseConfig = readFileSync(new URL("../supabase/config.toml", import.meta.url), "utf8");
const migrations = {
  grants: readFileSync(new URL("../supabase/migrations/20261231145541_tighten_public_schema_privileges.sql", import.meta.url), "utf8"),
  wallet: readFileSync(new URL("../supabase/migrations/20261231150800_server_authoritative_progress_and_rewards.sql", import.meta.url), "utf8"),
  profile: readFileSync(new URL("../supabase/migrations/20261231151407_tighten_private_access_and_profile_validation.sql", import.meta.url), "utf8"),
  rate: readFileSync(new URL("../supabase/migrations/20261231151454_add_edge_function_rate_limiting.sql", import.meta.url), "utf8"),
  avatar: readFileSync(new URL("../supabase/migrations/20261231151605_secure_avatar_storage_and_upload_permissions.sql", import.meta.url), "utf8"),
  idempotency: readFileSync(new URL("../supabase/migrations/20261231151827_make_progress_rewards_idempotent_across_resets.sql", import.meta.url), "utf8"),
  serialization: readFileSync(new URL("../supabase/migrations/20261231152326_serialize_reward_and_progress_mutations.sql", import.meta.url), "utf8"),
  cosmetics: readFileSync(new URL("../supabase/migrations/20261231152645_enforce_purchased_profile_cosmetics.sql", import.meta.url), "utf8"),
  focus: readFileSync(new URL("../supabase/migrations/20261231152800_remove_unverified_focus_reward_route.sql", import.meta.url), "utf8"),
  lessonBounds: readFileSync(new URL("../supabase/migrations/20261231152930_reject_out_of_range_lesson_rewards.sql", import.meta.url), "utf8"),
  mfa: readFileSync(new URL("../supabase/migrations/20261231153232_enforce_mfa_for_verified_accounts.sql", import.meta.url), "utf8"),
  progressPolicies: readFileSync(new URL("../supabase/migrations/20261231153555_remove_direct_progress_write_policies.sql", import.meta.url), "utf8"),
  privateFunctions: readFileSync(new URL("../supabase/migrations/20261231153952_least_privilege_private_function_execution.sql", import.meta.url), "utf8"),
  rpcRateLimits: readFileSync(new URL("../supabase/migrations/20261231154150_rate_limit_authenticated_application_rpcs.sql", import.meta.url), "utf8"),
  verifiedRewards: readFileSync(new URL("../supabase/migrations/20261231155038_verify_ear_training_and_focus_rewards_server_side.sql", import.meta.url), "utf8"),
  privateSessionPolicies: readFileSync(new URL("../supabase/migrations/20261231155349_explicitly_deny_client_access_to_private_session_tables.sql", import.meta.url), "utf8"),
  focusExpiry: readFileSync(new URL("../supabase/migrations/20261231155533_expire_focus_sessions_before_late_completion.sql", import.meta.url), "utf8"),
  performance: readFileSync(new URL("../supabase/migrations/20270101131127_optimise_private_foreign_key_indexes_and_mfa_rls.sql", import.meta.url), "utf8"),
};

test("all inline JavaScript parses", () => {
  const blocks = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)]
    .map((match) => match[1]).filter((source) => source.trim());
  assert.ok(blocks.length >= 1, "expected inline bootstrap script");
  blocks.forEach((source, index) => new Script(source, { filename: "inline-" + (index + 1) + ".js" }));
  new Script(academy, { filename: "academy.js" });
});

test("HTML escaping blocks stored markup and script payloads", () => {
  const line = app.split("\n").find((value) => value.startsWith("function esc(v)"));
  assert.ok(line, "HTML escaping helper must exist");
  const esc = new Function(line + "; return esc;")();
  assert.equal(esc('<img src=x onerror=alert(1)>'), "&lt;img src=x onerror=alert(1)&gt;");
  assert.equal(esc('" onmouseover="alert(1)'), "&quot; onmouseover=&quot;alert(1)");
});

test("chord lab escapes all values before inserting dynamic HTML", () => {
  assert.match(app, /innerHTML="<strong>"\+esc\(root\)\+esc\(suffix\)/);
  assert.match(app, /esc\(notes\.join\(" · "\)\)/);
  assert.match(app, /esc\(f\[f\.length-1\]\)/);
});

test("saved song URLs reject script and non-HTTPS schemes", () => {
  const line = app.split("\n").find((value) => value.startsWith("function safeHttpsUrl(value)"));
  assert.ok(line, "safeHttpsUrl helper must exist");
  const safeHttpsUrl = new Function("URL", line + "; return safeHttpsUrl;")(URL);
  assert.equal(safeHttpsUrl("javascript:alert(1)"), "");
  assert.equal(safeHttpsUrl("data:text/app,test"), "");
  assert.equal(safeHttpsUrl("http://example.com/image.png"), "");
  assert.equal(safeHttpsUrl("/relative/path"), "");
  assert.equal(safeHttpsUrl("https://example.com/image.png"), "https://example.com/image.png");
});

test("Spotify lookup state is initialized without a temporal-dead-zone failure", () => {
  assert.match(app, /var lookupMatches=\[\];/);
  assert.match(app, /lookupMatches=data\.tracks\?\.items\|\|\[\]/);
  assert.match(app, /function chooseTrack\(i\)\{let t=lookupMatches\[i\]/);
});

test("lesson Previous and Next controls share the footer row", () => {
  assert.match(app, /id="coursePrevious"[^>]*hidden/);
  assert.match(app, /id="coursePrevious" onclick="changeLearningStep\(-1\)"/);
  assert.match(app, /course\.learnStep<d\.learn\.length-1\?"Next →"/);
  assert.doesNotMatch(app, /Next idea/);
  assert.match(app, /course-footer-actions[^}]*|<div class="course-footer-actions">[\s\S]*?id="coursePrevious"[\s\S]*?id="courseNext"/);
});

test("Spotify artwork URLs are HTTPS-validated before HTML insertion", () => {
  assert.match(app, /let art=safeHttpsUrl\(t\.album\?\.images/);
  assert.match(app, /esc\(art\)/);
});

test("song rendering escapes fields, allowlists status and binds safe per-button actions", () => {
  assert.match(app, /\['learning','play','mastered'\]\.includes\(s\.status\)/);
  assert.match(app, /cover=safeHttpsUrl\(s\.cover\)/);
  assert.match(app, /songUrl=safeHttpsUrl\(s\.link\)/);
  assert.match(app, /spotifyUrl=safeHttpsUrl\(s\.spotifyUrl\)/);
  assert.match(app, /data-song-id=/);
  assert.match(app, /data-song-action/);
  assert.match(app, /querySelectorAll\('button\[data-song-action\]'\)/);
  assert.match(app, /button\.addEventListener\('click'/);
  assert.match(app, /type="button"[^>]*data-song-action=/);
  assert.doesNotMatch(app, /onclick="(?:editSong|deleteSong)\(/);
  assert.match(app, /esc\(s\.name\)/);
  assert.match(app, /esc\(s\.notes\)/);
});

test("external song links open without opener access", () => {
  assert.match(app, /rel="noopener noreferrer nofollow"/);
});

test("signed-in progress and purchases use server RPCs, not direct table writes", () => {
  assert.match(app, /rpc\("save_academy_progress"/);
  assert.match(app, /rpc\("load_academy_progress"/);
  assert.match(app, /rpc\("check_academy_test_answer"/);
  assert.match(app, /rpc\("buy_academy_reward"/);
  assert.match(app, /rpc\("claim_academy_reward"/);
  assert.doesNotMatch(app, /\.from\(["']user_progress["']\)\.upsert/);
});

test("server-controlled wallet fields override local progress after sync", () => {
  assert.match(app, /function applyTrustedProgressFields/);
  assert.match(app, /"xp","spendableXP","purchasedRewards","moduleRewards","completed"/);
  assert.match(app, /"activeTheme","equippedTitle"/);
  assert.match(migrations.wallet, /v_safe := p_state - array/);
  assert.match(migrations.wallet, /revoke all privileges on table public\.user_progress/);
  assert.match(migrations.wallet, /grant select on table public\.user_progress to authenticated/);
});

test("purchase and lesson rewards are server-side and idempotent across resets", () => {
  assert.match(migrations.wallet, /create table if not exists private\.academy_wallets/);
  assert.match(migrations.wallet, /create table if not exists private\.academy_lesson_completions/);
  assert.match(migrations.wallet, /create table if not exists private\.academy_reward_events/);
  assert.match(migrations.wallet, /when 'title-legend' then 3500/);
  assert.match(migrations.idempotency, /lesson:/);
  assert.match(migrations.idempotency, /module:/);
  assert.match(migrations.idempotency, /Keep the one-time reward ledger so reset cannot reissue rewards/);
});

test("authenticated application RPCs have per-user server-side rate limits", () => {
  assert.match(migrations.rpcRateLimits, /private\.consume_user_rate_limit/);
  assert.match(migrations.rpcRateLimits, /extensions\.digest/);
  assert.match(migrations.rpcRateLimits, /auth\.uid\(\) is distinct from p_user_id/);
  assert.match(migrations.rpcRateLimits, /current_user <> ''postgres''/);
  assert.match(migrations.rpcRateLimits, /v_action:='test';v_limit:=120/);
  assert.match(migrations.rpcRateLimits, /v_action:='purchase';v_limit:=10/);
});

test("focus-session rewards reject sessions older than two hours", () => {
  assert.match(migrations.focusExpiry, /v_started < now\(\)-interval '2 hours'/);
  assert.match(migrations.focusExpiry, /focus session expired/i);
});

test("private challenge and focus-session tables explicitly deny client access", () => {
  assert.match(migrations.privateSessionPolicies, /academy_ear_training_challenges/);
  assert.match(migrations.privateSessionPolicies, /academy_focus_sessions/);
  assert.match(migrations.privateSessionPolicies, /as restrictive for all to anon,authenticated/);
  assert.match(migrations.privateSessionPolicies, /using \(false\) with check \(false\)/);
});

test("ear-training and focus rewards require server-created, one-time challenges", () => {
  assert.match(migrations.verifiedRewards, /academy_ear_training_challenges/);
  assert.match(migrations.verifiedRewards, /submit_academy_ear_training/);
  assert.match(migrations.verifiedRewards, /jsonb_array_length\(p_answers\)<>10/);
  assert.match(migrations.verifiedRewards, /v_score>=8/);
  assert.match(migrations.verifiedRewards, /academy_focus_sessions/);
  assert.match(migrations.verifiedRewards, /now\(\)-interval '15 minutes'/);
  assert.match(migrations.verifiedRewards, /p_reward_type='practical'/);
  assert.match(migrations.verifiedRewards, /Pass the lesson mastery test before claiming its practical reward/);
  assert.doesNotMatch(migrations.verifiedRewards, /p_reward_type='ear_training'/);
  assert.match(app, /rpc\("start_academy_ear_training"/);
  assert.match(app, /rpc\("submit_academy_ear_training"/);
  assert.match(app, /rpc\("start_academy_focus_session"/);
  assert.match(app, /rpc\("complete_academy_focus_session"/);
  assert.doesNotMatch(app, /awardServerReward\("ear_training"/);
});

test("private database functions use least-privilege execution grants", () => {
  assert.match(migrations.privateFunctions, /revoke execute on all functions in schema private from public, anon, authenticated/);
  assert.match(migrations.privateFunctions, /grant execute on function private\.save_academy_progress\(jsonb\) to authenticated/);
  assert.match(migrations.privateFunctions, /revoke execute on functions from public, anon, authenticated/);
});

test("cloud progress is read-only through the public Data API", () => {
  assert.match(migrations.progressPolicies, /drop policy if exists .*create their own progress/i);
  assert.match(migrations.progressPolicies, /drop policy if exists .*update their own progress/i);
  assert.doesNotMatch(app, /\.from\(["']user_progress["']\)\.(?:insert|upsert|update|delete)/);
});

test("API roles cannot truncate protected application tables", () => {
  assert.match(migrations.grants, /revoke all privileges on table public\.profiles, public\.user_progress/);
  assert.match(migrations.grants, /grant select, update on table public\.profiles to authenticated/);
  const grantsSql = migrations.grants.replace(/--.*$/gm, "");
  assert.doesNotMatch(grantsSql, /grant[^;]*truncate/i);
});

test("avatar storage is private and direct client uploads are removed", () => {
  assert.match(migrations.avatar, /set public=false/);
  assert.match(migrations.avatar, /drop policy if exists .*upload their own avatar/i);
  assert.match(migrations.avatar, /drop policy if exists .*update their own avatar/i);
  assert.match(app, /functions\/v1\/upload-avatar/);
  assert.match(app, /createSignedUrl\(data\.avatar_path,3600\)/);
  assert.doesNotMatch(app, /\.storage\.from\(["']avatars["']\)\.upload\(/);
});

test("avatar cleanup cannot delete another user's or a traversed storage path", () => {
  const match = avatar.match(/function isSafeOwnedAvatarPath\(path: unknown, userId: string\): path is string \{[\s\S]*?\n\}/);
  assert.ok(match, "owned avatar path validator must exist");
  const validator = new Function(match[0].replace(/: unknown|: string|: path is string/g, "") + "; return isSafeOwnedAvatarPath;")();
  assert.equal(validator("user-123/123456.jpg", "user-123"), true);
  assert.equal(validator("other-user/123456.jpg", "user-123"), false);
  assert.equal(validator("user-123/../other-user/123456.jpg", "user-123"), false);
  assert.equal(validator("user-123\\\\other-user.jpg", "user-123"), false);
  assert.equal(validator("https://example.com/avatar.jpg", "user-123"), false);
});

test("avatar Edge Function validates authentication, size, MIME and file signature", () => {
  assert.match(supabaseConfig, /\[functions\.upload-avatar\]\s+verify_jwt = true/);
  assert.match(avatar, /auth\.getUser\(token\)/);
  assert.match(avatar, /5 \* 1024 \* 1024/);
  assert.match(avatar, /identifyImage\(bytes\)/);
  assert.match(avatar, /detected !== file\.type/);
  assert.match(avatar, /stripImageMetadata\(bytes, detected\)/);
  assert.match(avatar, /stripJpegMetadata/);
  assert.match(avatar, /stripPngMetadata/);
  assert.match(avatar, /stripWebpMetadata/);
  assert.match(avatar, /stripGifComments/);
  assert.match(avatar, /getImageDimensions\(bytes, detected\)/);
  assert.match(avatar, /width > 4096/);
  assert.match(avatar, /16000000/);
  assert.match(avatar, /p_limit: 10, p_window_seconds: 3600/);
  assert.match(avatar, /rpc\("user_mfa_required"\)/);
  assert.match(avatar, /claims\.aal !== "aal2"/);
  assert.match(avatar, /contentLength/);
  assert.match(avatar, /readBodyWithinLimit\(req, 5 \* 1024 \* 1024 \+ 65536\)/);
  assert.match(avatar, /boundedRequest\.formData\(\)/);
  assert.match(avatar, /oldProfile\?\.avatar_path/);
  assert.doesNotMatch(avatar, /file\.name/);
});

test("Spotify catalogue endpoint validates inputs and rate-limits public requests", () => {
  assert.match(supabaseConfig, /\[functions\.spotify-catalogue\]\s+verify_jwt = false/);
  assert.match(spotify, /p_limit: 30, p_window_seconds: 60/);
  assert.match(spotify, /q\.length > 120/);
  assert.match(spotify, /new URLSearchParams/);
  assert.match(spotify, /limit: "8"/);
  assert.match(spotify, /AbortController/);
  assert.doesNotMatch(spotify, /Access-Control-Allow-Origin": "\*"/);
  assert.match(spotify, /cf-connecting-ip/);
  assert.doesNotMatch(spotify, /x-forwarded-for/);
});

test("browser policy restricts external sources and referrer leakage", () => {
  assert.match(app, /Content-Security-Policy/);
  assert.match(app, /default-src 'self'/);
  assert.match(app, /script-src 'self' 'unsafe-inline' https:\/\/cdn\.jsdelivr\.net https:\/\/unpkg\.com;/);
  assert.match(app, /https:\/\/unpkg\.com\/@supabase\/supabase-js@2\.121\.0/);
  assert.match(app, /object-src 'none'/);
  assert.match(app, /base-uri 'self'/);
  assert.match(app, /form-action 'self'/);
  assert.match(app, /upgrade-insecure-requests/);
  assert.match(app, /strict-origin-when-cross-origin/);
});

test("lesson reward RPC rejects nonexistent lesson indices", () => {
  assert.match(migrations.lessonBounds, /p_lesson_index<lesson_count/);
  assert.match(migrations.lessonBounds, /delete from private\.academy_test_questions/);
});

test("enrolled MFA accounts are enforced at database and storage boundaries", () => {
  assert.match(migrations.mfa, /auth\.mfa_factors/);
  assert.match(migrations.mfa, /private\.enforce_user_mfa/);
  assert.match(migrations.mfa, /as restrictive for all to authenticated/i);
  assert.match(migrations.mfa, /auth\.jwt\(\)->>'aal'/);
  assert.match(app, /auth\.mfa\.getAuthenticatorAssuranceLevel/);
  assert.match(app, /auth\.mfa\.challenge/);
  assert.match(app, /auth\.mfa\.verify/);
  assert.match(app, /auth\.mfa\.enroll/);
  assert.match(app, /auth\.mfa\.unenroll/);
  assert.match(app, /if\(factor\)\{/);
});

test("unverified focus-session reward route is not exposed", () => {
  assert.match(migrations.focus, /focus_session/);
  assert.match(migrations.focus, /Could not remove unused focus-session reward route/);
});

test("equipped themes and titles must exist in the server-owned purchase ledger", () => {
  assert.match(migrations.cosmetics, /activeTheme/);
  assert.match(migrations.cosmetics, /equippedTitle/);
  assert.match(migrations.cosmetics, /theme-platinum/);
  assert.match(migrations.cosmetics, /title-legend/);
});

test("wallet, reward claims and resets serialize concurrent mutations", () => {
  assert.match(migrations.serialization, /academy_wallets where user_id=v_user for update/);
  assert.match(migrations.serialization, /private\.check_academy_test_answer/);
  assert.match(migrations.serialization, /private\.claim_academy_reward/);
  assert.match(migrations.serialization, /private\.reset_academy_stats/);
});

test("profile data has server-side size and path constraints", () => {
  assert.match(migrations.profile, /profiles_display_name_length/);
  assert.match(migrations.profile, /profiles_bio_length/);
  assert.match(migrations.profile, /profiles_favourite_genres_count/);
  assert.match(migrations.profile, /profiles_avatar_path_owner/);
  assert.match(migrations.avatar, /revoke update\(avatar_path\)/);
});

test("daily-goal dates use the same UTC day as server reward ledgers", () => {
  assert.match(app, /function serverDateKey\(\)\{return new Date\(\)\.toISOString\(\)\.slice\(0,10\)\}/);
  assert.match(app, /function qualifyDailyGoal\(reason\)\{const today=serverDateKey\(\)/);
  assert.match(app, /goalDone=state\.dailyGoalDate===serverDateKey\(\)/);
});

test("account recovery uses generic responses and a stronger new-password policy", () => {
  assert.match(app, /resetPasswordForEmail/);
  assert.match(app, /updateUser\(\{password\}\)/);
  assert.match(app, /PASSWORD_RECOVERY/);
  assert.match(app, /12,\}/);
  assert.match(app, /We do not reveal whether the address is registered/);
});

test("signup responses do not disclose whether an email address exists", () => {
  assert.doesNotMatch(app, /An account may already exist with this email address/);
  assert.match(app, /We do not reveal whether an address is registered/);
  assert.match(app, /user_already_exists/);
});

test("current source files contain no common high-risk credential formats", () => {
  const sources = app + "\n" + spotify + "\n" + avatar;
  assert.doesNotMatch(sources, /sk_live_[A-Za-z0-9]+|ghp_[A-Za-z0-9]+|github_pat_[A-Za-z0-9_]+|sb_secret_[A-Za-z0-9_-]+|-----BEGIN PRIVATE KEY-----|AKIA[0-9A-Z]{16}/);
  assert.doesNotMatch(app, /SPOTIFY_CLIENT_SECRET\s*[:=]\s*["'][^"']+/);
});

test("frontend contains no Supabase service-role or secret API key", () => {
  assert.doesNotMatch(app, /service_role/i);
  assert.doesNotMatch(app, /sb_secret_[A-Za-z0-9_-]+/);
});

test("visible deployment version marker is present and numeric", () => {
  assert.match(app, /Testing build · Version \d+/);
  assert.equal((app.match(/Testing build · Version \d+/g)||[]).length, 1);
});


test("song library saves reliably and preserves IDs for edit and delete actions", () => {
  assert.ok(app.includes('id="saveSongButton" type="submit">Save song'));
  assert.ok(app.includes('onsubmit="return saveSongForm(event)"'));
  assert.ok(app.includes("async function saveSongForm(e)"));
  assert.ok(app.includes("if(!form.reportValidity()||button.disabled)return"));
  assert.ok(app.includes("const index=state.songs.findIndex(item=>String(item.id)===String(id))"));
  assert.ok(app.includes("id=String(s.id||''),cover=safeHttpsUrl(s.cover)"));
  assert.ok(app.includes("function editSong(id){const song=state.songs.find(item=>String(item.id)===String(id))"));
  assert.ok(app.includes("async function deleteSong(id)"));
  assert.ok(app.includes("clearTimeout(cloudSaveTimer);await saveCloudProgress(true)"));
});

test("Spotify catalogue requests are cached in memory and concurrent duplicates are shared", () => {
  assert.match(app, /const spotifyCatalogueCache=new Map\(\),spotifyCataloguePending=new Map\(\)/);
  assert.match(app, /expiresAt:Date\.now\(\)\+300000/);
  assert.match(app, /if\(spotifyCataloguePending\.has\(key\)\)return spotifyCataloguePending\.get\(key\)/);
  assert.match(app, /while\(spotifyCatalogueCache\.size>40\)/);
  assert.doesNotMatch(app, /localStorage\.setItem\([^,]*(?:spotify|catalogue)/i);
});

test("song artwork uses small, lazy-decoded image resources", () => {
  assert.match(app, /images\[images\.length-1\]\?\.url/);
  assert.match(app, /loading="lazy" decoding="async" width="58" height="58"/);
});

test("Spotify Edge Function caches only public catalogue data after rate limiting", () => {
  assert.match(spotify, /const catalogueCache = new Map/);
  assert.match(spotify, /if \(cached && cached\.expiresAt > Date\.now\(\)\)/);
  assert.match(spotify, /rememberCatalogue\(cacheKey, body\)/);
  assert.match(spotify, /public, max-age=300/);
  assert.match(spotify, /await rateAllowed\(req\)/);
  assert.match(spotify, /while \(catalogueCache\.size > 100\)/);
});

test("database performance migration adds only FK indexes and keeps MFA RLS checks restrictive", () => {
  assert.match(migrations.performance, /on private\.academy_ear_training_challenges \(user_id\)/);
  assert.match(migrations.performance, /on private\.academy_lesson_completions \(module_id\)/);
  assert.match(migrations.performance, /on private\.academy_test_attempts \(module_id, lesson_index, question_index\)/);
  assert.match(migrations.performance, /on private\.academy_wallets \(learning_start_module\)/);
  assert.match(migrations.performance, /as restrictive/);
  assert.match(migrations.performance, /select private\.user_has_verified_mfa\(\(select auth\.uid\(\)\)\)/);
  assert.match(migrations.performance, /select auth\.jwt\(\)/);
});

test("profile loading selects only required columns and safely reuses signed avatar URLs", () => {
  assert.match(app, /select\("username,display_name,bio,favourite_genres,visibility,avatar_path"\)/);
  assert.match(app, /academyAvatarSignedCache/);
  assert.match(app, /cached\.expiresAt>Date\.now\(\)\+60000/);
  assert.match(app, /expiresAt:Date\.now\(\)\+1800000/);
  assert.match(app, /if\(academyUser\?\.id!==userId\)return/);
});
