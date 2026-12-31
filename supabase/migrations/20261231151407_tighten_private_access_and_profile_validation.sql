
begin;
alter table private.academy_test_attempts drop constraint if exists academy_test_attempts_attempt_count_check;
alter table private.academy_test_attempts add constraint academy_test_attempts_attempt_count_check check(attempt_count between 0 and 1000);
do $$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.check_academy_test_answer(integer,integer,integer,integer)'::regprocedure);
 v_def := replace(v_def, 'elsif v_attempts>=8 then', 'elsif v_attempts>=1000 then');
 v_def := replace(v_def, 'greatest(0,7-v_attempts)', 'greatest(0,999-v_attempts)');
 execute v_def;
 v_def := pg_get_functiondef('private.claim_academy_reward(text,text)'::regprocedure);
 v_def := replace(v_def, 'p_event_id=v_today::text',
   '(case when p_event_id ~ ''^[0-9]{4}-[0-9]{2}-[0-9]{2}$'' then p_event_id::date between v_today-1 and v_today+1 else false end)');
 v_def := replace(v_def, 'daily_goal_date=v_today,','daily_goal_date=p_event_id::date,');
 execute v_def;
end $$;
alter table private.academy_modules enable row level security;
do $$
declare t text;
begin
 foreach t in array array['academy_modules','academy_wallets','academy_lesson_completions','academy_test_questions','academy_test_attempts','academy_reward_events'] loop
  execute format('drop policy if exists deny_api_access on private.%I',t);
  execute format('create policy deny_api_access on private.%I for all to anon, authenticated using (false) with check (false)',t);
 end loop;
end $$;
alter table public.profiles
  add constraint profiles_display_name_length check(display_name is null or length(display_name)<=40),
  add constraint profiles_bio_length check(bio is null or length(bio)<=160),
  add constraint profiles_favourite_genres_count check(cardinality(favourite_genres)<=12),
  add constraint profiles_favourite_genres_safe check(length(array_to_string(favourite_genres,''))<=384 and array_to_string(favourite_genres,'') !~ '[[:cntrl:]]'),
  add constraint profiles_avatar_path_owner check(avatar_path is null or avatar_path ~ ('^'||id::text||'/[0-9]{1,20}[.][A-Za-z0-9]{1,8}$'));
revoke update on table public.profiles from authenticated;
grant update(username,display_name,bio,avatar_path,visibility,favourite_genres,updated_at) on table public.profiles to authenticated;
commit;
