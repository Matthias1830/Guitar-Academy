
begin;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create table if not exists private.academy_modules(
 module_id integer primary key check(module_id between 0 and 23),
 lesson_count integer not null check(lesson_count between 1 and 20),
 sequence_position integer not null unique check(sequence_position between 1 and 24)
);
insert into private.academy_modules(module_id,lesson_count,sequence_position)
values (0,8,6),
(1,4,17),
(2,4,8),
(3,4,20),
(4,4,12),
(5,4,21),
(6,4,7),
(7,6,10),
(8,5,11),
(9,5,14),
(10,4,18),
(11,5,15),
(12,8,19),
(13,5,22),
(14,5,13),
(15,5,16),
(16,4,9),
(17,5,23),
(18,7,24),
(19,4,1),
(20,4,2),
(21,4,3),
(22,4,4),
(23,4,5)
on conflict(module_id) do update set lesson_count=excluded.lesson_count,sequence_position=excluded.sequence_position;

create table if not exists private.academy_wallets(
 user_id uuid primary key references auth.users(id) on delete cascade,
 total_xp integer not null default 0 check(total_xp between 0 and 10000000),
 spendable_xp integer not null default 0 check(spendable_xp between 0 and 10000000),
 purchased_rewards text[] not null default '{}',
 module_rewards integer[] not null default '{}',
 streak integer not null default 0 check(streak between 0 and 100000),
 last_active_date date,
 daily_goal_date date,
 daily_goal_reason text not null default '',
 learning_start_module integer not null default 19 references private.academy_modules(module_id),
 updated_at timestamptz not null default now(),
 check(spendable_xp <= total_xp)
);
alter table private.academy_wallets enable row level security;

create table if not exists private.academy_lesson_completions(
 user_id uuid not null references auth.users(id) on delete cascade,
 module_id integer not null references private.academy_modules(module_id),
 lesson_index integer not null check(lesson_index >= 0),
 completed_at timestamptz not null default now(),
 primary key(user_id,module_id,lesson_index)
);
alter table private.academy_lesson_completions enable row level security;

create table if not exists private.academy_test_questions(
 module_id integer not null references private.academy_modules(module_id),
 lesson_index integer not null check(lesson_index >= 0),
 question_index integer not null check(question_index >= 0),
 correct_choice integer not null check(correct_choice >= 0),
 choice_count integer not null check(choice_count between 2 and 8),
 primary key(module_id,lesson_index,question_index),
 check(correct_choice < choice_count)
);
alter table private.academy_test_questions enable row level security;
insert into private.academy_test_questions(module_id,lesson_index,question_index,correct_choice,choice_count)
values (0,0,0,0,4),
(0,0,1,0,4),
(0,0,2,1,4),
(0,1,0,0,4),
(0,1,1,0,4),
(0,1,2,0,4),
(0,2,0,0,4),
(0,2,1,0,4),
(0,2,2,0,4),
(0,3,0,0,4),
(0,3,1,0,4),
(0,3,2,0,2),
(14,0,0,0,4),
(14,1,0,0,4),
(14,2,0,0,4),
(15,0,0,0,4),
(15,1,0,0,4),
(15,2,0,0,4),
(6,0,0,0,4),
(6,0,1,0,4),
(6,0,2,0,4),
(6,1,0,0,4),
(6,1,1,0,4),
(6,1,2,0,4),
(6,2,0,0,4),
(6,2,1,0,4),
(6,2,2,0,4),
(6,3,0,0,4),
(6,3,1,0,4),
(6,3,2,0,4),
(7,0,0,0,4),
(7,0,1,0,4),
(7,0,2,0,4),
(7,1,0,0,4),
(7,1,1,0,4),
(7,1,2,0,4),
(7,2,0,0,4),
(7,2,1,0,4),
(7,2,2,0,4),
(7,3,0,0,4),
(7,3,1,0,4),
(7,3,2,0,4),
(8,0,0,0,4),
(8,0,1,0,4),
(8,0,2,0,4),
(8,1,0,0,4),
(8,1,1,0,4),
(8,1,2,0,4),
(8,2,0,0,4),
(8,2,1,0,4),
(8,2,2,0,4),
(8,3,0,0,4),
(8,3,1,0,4),
(8,3,2,0,4),
(9,0,0,0,4),
(9,0,1,0,4),
(9,0,2,0,4),
(9,1,0,0,4),
(9,1,1,0,4),
(9,1,2,0,4),
(9,2,0,0,4),
(9,2,1,0,4),
(9,2,2,0,4),
(9,3,0,0,4),
(9,3,1,0,4),
(9,3,2,0,4),
(10,0,0,0,4),
(10,0,1,0,4),
(10,0,2,0,4),
(10,1,0,0,4),
(10,1,1,0,4),
(10,1,2,0,4),
(10,2,0,0,4),
(10,2,1,0,4),
(10,2,2,0,4),
(10,3,0,0,4),
(10,3,1,0,4),
(10,3,2,0,4),
(11,0,0,0,4),
(11,0,1,0,4),
(11,0,2,0,4),
(11,1,0,0,4),
(11,1,1,0,4),
(11,1,2,0,4),
(11,2,0,0,4),
(11,2,1,0,4),
(11,2,2,0,4),
(11,3,0,0,4),
(11,3,1,0,4),
(11,3,2,0,4),
(12,0,0,0,4),
(12,0,1,0,4),
(12,0,2,0,4),
(12,1,0,0,4),
(12,1,1,0,4),
(12,1,2,0,4),
(12,2,0,0,4),
(12,2,1,0,4),
(12,2,2,0,4),
(12,3,0,0,4),
(12,3,1,0,4),
(12,3,2,0,4),
(13,0,0,0,4),
(13,0,1,0,4),
(13,0,2,0,4),
(13,1,0,0,4),
(13,1,1,0,4),
(13,1,2,0,4),
(13,2,0,0,4),
(13,2,1,0,4),
(13,2,2,0,4),
(13,3,0,0,4),
(13,3,1,0,4),
(13,3,2,0,4),
(16,0,0,0,4),
(16,0,1,0,4),
(16,0,2,0,4),
(16,1,0,0,4),
(16,1,1,0,4),
(16,1,2,0,4),
(16,2,0,0,4),
(16,2,1,0,4),
(16,2,2,0,4),
(16,3,0,0,4),
(16,3,1,0,4),
(16,3,2,0,4),
(17,0,0,0,4),
(17,0,1,0,4),
(17,0,2,0,4),
(17,1,0,0,4),
(17,1,1,0,4),
(17,1,2,0,4),
(17,2,0,0,4),
(17,2,1,0,4),
(17,2,2,0,4),
(17,3,0,0,4),
(17,3,1,0,4),
(17,3,2,0,4),
(18,0,0,0,4),
(18,0,1,0,4),
(18,0,2,0,4),
(18,1,0,0,4),
(18,1,1,0,4),
(18,1,2,0,4),
(18,2,0,0,4),
(18,2,1,0,4),
(18,2,2,0,4),
(18,3,0,0,4),
(18,3,1,0,4),
(18,3,2,0,4),
(1,0,0,1,4),
(1,0,1,1,4),
(1,0,2,3,4),
(1,1,0,0,4),
(1,1,1,0,4),
(1,1,2,0,4),
(1,2,0,2,4),
(1,2,1,0,4),
(1,2,2,1,4),
(1,3,0,0,4),
(1,3,1,0,4),
(1,3,2,0,4),
(2,0,0,0,4),
(2,0,1,0,4),
(2,0,2,0,4),
(2,1,0,0,4),
(2,1,1,0,4),
(2,1,2,0,4),
(2,2,0,0,4),
(2,2,1,0,4),
(2,2,2,0,4),
(2,3,0,0,4),
(2,3,1,0,4),
(2,3,2,0,4),
(3,0,0,0,4),
(3,0,1,0,4),
(3,0,2,0,4),
(3,1,0,0,4),
(3,1,1,0,4),
(3,1,2,0,4),
(3,2,0,0,4),
(3,2,1,0,4),
(3,2,2,0,4),
(3,3,0,0,4),
(3,3,1,0,4),
(3,3,2,0,4),
(4,0,0,0,4),
(4,0,1,0,4),
(4,0,2,0,4),
(4,1,0,0,4),
(4,1,1,0,4),
(4,1,2,0,4),
(4,2,0,0,4),
(4,2,1,0,4),
(4,2,2,0,4),
(4,3,0,0,4),
(4,3,1,0,4),
(4,3,2,0,4),
(5,0,0,0,4),
(5,0,1,0,4),
(5,0,2,0,4),
(5,1,0,0,4),
(5,1,1,0,4),
(5,1,2,0,4),
(5,2,0,0,4),
(5,2,1,0,4),
(5,2,2,0,4),
(5,3,0,0,4),
(5,3,1,0,4),
(5,3,2,0,4),
(19,0,0,0,3),
(19,0,1,0,3),
(19,1,0,0,3),
(19,1,1,0,3),
(19,2,0,0,3),
(19,2,1,0,3),
(19,3,0,0,3),
(19,3,1,0,3),
(20,0,0,0,3),
(20,0,1,0,3),
(20,1,0,0,3),
(20,1,1,0,3),
(20,2,0,0,3),
(20,2,1,0,3),
(20,3,0,0,3),
(20,3,1,0,3),
(21,0,0,0,3),
(21,0,1,0,3),
(21,1,0,0,3),
(21,1,1,0,3),
(21,2,0,0,3),
(21,2,1,0,3),
(21,3,0,0,3),
(21,3,1,0,3),
(22,0,0,0,3),
(22,0,1,0,3),
(22,1,0,0,3),
(22,1,1,0,3),
(22,2,0,0,3),
(22,2,1,0,3),
(22,3,0,0,3),
(22,3,1,0,3),
(23,0,0,0,3),
(23,0,1,0,3),
(23,1,0,0,3),
(23,1,1,0,3),
(23,2,0,0,3),
(23,2,1,0,3),
(23,3,0,0,3),
(23,3,1,0,3),
(7,4,0,0,4),
(7,4,1,0,4),
(7,4,2,0,4),
(8,4,0,0,4),
(8,4,1,0,4),
(8,4,2,0,4),
(9,4,0,0,4),
(9,4,1,0,4),
(9,4,2,0,4),
(15,4,0,0,4),
(15,4,1,0,4),
(15,4,2,0,4),
(11,4,0,0,4),
(11,4,1,0,4),
(11,4,2,0,4),
(13,4,0,0,4),
(13,4,1,0,4),
(13,4,2,0,4),
(17,4,0,0,4),
(17,4,1,0,4),
(17,4,2,0,4),
(14,4,0,0,4),
(14,4,1,0,4),
(14,4,2,0,4),
(12,4,0,0,4),
(12,4,1,0,4),
(12,4,2,0,4),
(12,5,0,0,4),
(12,5,1,0,4),
(12,5,2,0,4),
(12,6,0,0,4),
(12,6,1,0,4),
(12,6,2,0,4),
(12,7,0,0,4),
(12,7,1,0,4),
(12,7,2,0,4),
(7,5,0,0,4),
(7,5,1,0,4),
(7,5,2,0,4),
(17,5,0,0,4),
(17,5,1,0,4),
(17,5,2,0,4)
on conflict(module_id,lesson_index,question_index) do update
set correct_choice=excluded.correct_choice,choice_count=excluded.choice_count;

create table if not exists private.academy_test_attempts(
 user_id uuid not null references auth.users(id) on delete cascade,
 module_id integer not null,
 lesson_index integer not null,
 question_index integer not null,
 attempt_count integer not null default 0 check(attempt_count between 0 and 8),
 is_correct boolean not null default false,
 updated_at timestamptz not null default now(),
 primary key(user_id,module_id,lesson_index,question_index),
 foreign key(module_id,lesson_index,question_index)
  references private.academy_test_questions(module_id,lesson_index,question_index)
  on delete cascade
);
alter table private.academy_test_attempts enable row level security;

create table if not exists private.academy_reward_events(
 user_id uuid not null references auth.users(id) on delete cascade,
 event_key text not null,
 event_type text not null,
 points integer not null check(points between 0 and 1000),
 created_at timestamptz not null default now(),
 primary key(user_id,event_key)
);
alter table private.academy_reward_events enable row level security;

-- Migrate existing cloud progress once, preserving earned balances, purchases,
-- streaks, selected start point, and all previously completed lesson IDs.
insert into private.academy_wallets(user_id,total_xp,spendable_xp,purchased_rewards,module_rewards,streak,last_active_date,daily_goal_date,daily_goal_reason,learning_start_module)
select
 p.user_id,
 case when coalesce(p.state->>'xp','') ~ '^[0-9]{1,8}$' then least(10000000,(p.state->>'xp')::integer) else 0 end,
 case when coalesce(p.state->>'spendableXP','') ~ '^[0-9]{1,8}$' then least(
   case when coalesce(p.state->>'xp','') ~ '^[0-9]{1,8}$' then least(10000000,(p.state->>'xp')::integer) else 0 end,
   (p.state->>'spendableXP')::integer
 ) else case when coalesce(p.state->>'xp','') ~ '^[0-9]{1,8}$' then least(10000000,(p.state->>'xp')::integer) else 0 end end,
 case when jsonb_typeof(p.state->'purchasedRewards')='array' then array(
   select value from jsonb_array_elements_text(p.state->'purchasedRewards') value
   where value = any(array['title-riff','theme-ocean','title-songwriter','theme-ember','theme-violet','title-stage','theme-midnight','title-session','theme-sunburst','theme-neon','title-virtuoso','theme-platinum','title-legend'])
 ) else '{}'::text[] end,
 case when jsonb_typeof(p.state->'moduleRewards')='array' then array(
   select value::integer from jsonb_array_elements_text(p.state->'moduleRewards') value
   where value ~ '^(0|[1-9]|1[0-9]|2[0-3])$'
 ) else '{}'::integer[] end,
 case when coalesce(p.state->>'streak','') ~ '^[0-9]{1,6}$' then least(100000,(p.state->>'streak')::integer) else 0 end,
 case when coalesce(p.state->>'lastActiveDate','') ~ '^\d{4}-\d{2}-\d{2}$' then (p.state->>'lastActiveDate')::date else null end,
 case when coalesce(p.state->>'dailyGoalDate','') ~ '^\d{4}-\d{2}-\d{2}$' then (p.state->>'dailyGoalDate')::date else null end,
 left(coalesce(p.state->>'dailyGoalReason',''),120),
 case when coalesce(p.state->>'learningStartModule','') ~ '^(0|[1-9]|1[0-9]|2[0-3])$' then (p.state->>'learningStartModule')::integer else 19 end
from public.user_progress p
on conflict(user_id) do nothing;

insert into private.academy_wallets(user_id)
select id from auth.users
on conflict(user_id) do nothing;

insert into private.academy_lesson_completions(user_id,module_id,lesson_index)
select p.user_id, split_part(x.lesson_id,'-',1)::integer, split_part(x.lesson_id,'-',2)::integer
from public.user_progress p
cross join lateral (
 select value as lesson_id from jsonb_array_elements_text(
  case when jsonb_typeof(p.state->'completed')='array' then p.state->'completed' else '[]'::jsonb end
 )
) x
join private.academy_modules m on m.module_id=split_part(x.lesson_id,'-',1)::integer
where x.lesson_id ~ '^(0|[1-9]|1[0-9]|2[0-3])-(0|[1-9]|1[0-9])$'
 and split_part(x.lesson_id,'-',2)::integer < m.lesson_count
on conflict do nothing;

create or replace function private.touch_academy_activity(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare v_today date := (now() at time zone 'UTC')::date;
begin
 update private.academy_wallets
 set streak = case
   when last_active_date = v_today then streak
   when last_active_date = v_today - 1 then least(streak + 1,100000)
   else 1
 end,
 last_active_date = v_today,
 updated_at = now()
 where user_id = p_user_id;
end;
$$;

create or replace function private.persist_academy_state(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_wallet private.academy_wallets%rowtype;
 v_state jsonb;
 v_completed jsonb;
begin
 select * into v_wallet from private.academy_wallets where user_id=p_user_id;
 if not found then raise exception 'Academy wallet not found'; end if;
 select coalesce(jsonb_agg(module_id::text || '-' || lesson_index::text order by module_id,lesson_index),'[]'::jsonb)
 into v_completed from private.academy_lesson_completions where user_id=p_user_id;
 select coalesce(state,'{}'::jsonb) into v_state from public.user_progress where user_id=p_user_id;
 v_state := (coalesce(v_state,'{}'::jsonb) - array[
   'xp','spendableXP','purchasedRewards','moduleRewards','completed',
   'streak','lastActiveDate','dailyGoalDate','dailyGoalReason','learningStartModule'
 ]) || jsonb_build_object(
   'xp',v_wallet.total_xp,
   'spendableXP',v_wallet.spendable_xp,
   'purchasedRewards',to_jsonb(v_wallet.purchased_rewards),
   'moduleRewards',to_jsonb(v_wallet.module_rewards),
   'completed',v_completed,
   'streak',v_wallet.streak,
   'lastActiveDate',coalesce(v_wallet.last_active_date::text,''),
   'dailyGoalDate',coalesce(v_wallet.daily_goal_date::text,''),
   'dailyGoalReason',v_wallet.daily_goal_reason,
   'learningStartModule',v_wallet.learning_start_module
 );
 insert into public.user_progress(user_id,state,updated_at)
 values(p_user_id,v_state,now())
 on conflict(user_id) do update set state=excluded.state,updated_at=now();
 return v_state;
end;
$$;

create or replace function private.save_academy_progress(p_state jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_safe jsonb;
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if p_state is null or jsonb_typeof(p_state)<>'object' then raise exception 'Invalid progress payload' using errcode='22023'; end if;
 if pg_column_size(p_state)>1048576 then raise exception 'Progress payload too large' using errcode='22023'; end if;
 v_safe := p_state - array[
   'xp','spendableXP','purchasedRewards','moduleRewards','completed',
   'streak','lastActiveDate','dailyGoalDate','dailyGoalReason','learningStartModule'
 ];
 insert into public.user_progress(user_id,state,updated_at) values(v_user,v_safe,now())
 on conflict(user_id) do update set state=public.user_progress.state || v_safe,updated_at=now();
 return private.persist_academy_state(v_user);
end;
$$;

create or replace function private.load_academy_progress()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 return private.persist_academy_state(v_user);
end;
$$;

create or replace function private.check_academy_test_answer(
 p_module_id integer,p_lesson_index integer,p_question_index integer,p_choice_index integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_correct_choice integer;
 v_attempts integer;
 v_is_correct boolean;
 v_question_count integer;
 v_passed_count integer;
 v_module_count integer;
 v_module_done integer;
 v_start_pos integer;
 v_current_pos integer;
 v_prev_module integer;
 v_completed boolean := false;
 v_newly_completed boolean := false;
 v_module_completed boolean := false;
 v_wallet jsonb;
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if p_module_id is null or p_lesson_index is null or p_question_index is null or p_choice_index is null
   or p_module_id not between 0 and 23 or p_lesson_index<0 or p_question_index<0 or p_choice_index<0 then
   raise exception 'Invalid answer request' using errcode='22023';
 end if;
 select correct_choice into v_correct_choice
 from private.academy_test_questions
 where module_id=p_module_id and lesson_index=p_lesson_index
   and question_index=p_question_index and p_choice_index < choice_count;
 if not found then raise exception 'Question or answer choice not found' using errcode='22023'; end if;

 if exists(select 1 from private.academy_lesson_completions
   where user_id=v_user and module_id=p_module_id and lesson_index=p_lesson_index) then
   return jsonb_build_object('correct',p_choice_index=v_correct_choice,'completed',true,'newly_completed',false,
     'wallet',private.persist_academy_state(v_user));
 end if;

 insert into private.academy_test_attempts(user_id,module_id,lesson_index,question_index)
 values(v_user,p_module_id,p_lesson_index,p_question_index)
 on conflict(user_id,module_id,lesson_index,question_index) do nothing;
 select attempt_count,is_correct into v_attempts,v_is_correct
 from private.academy_test_attempts
 where user_id=v_user and module_id=p_module_id and lesson_index=p_lesson_index and question_index=p_question_index
 for update;
 if v_is_correct then
   v_is_correct := true;
 elsif v_attempts>=8 then
   return jsonb_build_object('correct',false,'attempts_remaining',0,'completed',false);
 else
   v_is_correct := p_choice_index=v_correct_choice;
   update private.academy_test_attempts
   set attempt_count=attempt_count+1,is_correct=v_is_correct,updated_at=now()
   where user_id=v_user and module_id=p_module_id and lesson_index=p_lesson_index and question_index=p_question_index;
 end if;

 if not v_is_correct then
   return jsonb_build_object('correct',false,'attempts_remaining',greatest(0,7-v_attempts),'completed',false);
 end if;

 select count(*) into v_question_count from private.academy_test_questions
 where module_id=p_module_id and lesson_index=p_lesson_index;
 select count(*) into v_passed_count from private.academy_test_attempts
 where user_id=v_user and module_id=p_module_id and lesson_index=p_lesson_index and is_correct;
 if v_question_count=0 or v_passed_count<v_question_count then
   return jsonb_build_object('correct',true,'completed',false,'newly_completed',false);
 end if;

 if p_lesson_index>0 and not exists(
   select 1 from private.academy_lesson_completions
   where user_id=v_user and module_id=p_module_id and lesson_index=p_lesson_index-1
 ) then
   return jsonb_build_object('correct',true,'completed',false,'prerequisite_missing',true);
 end if;

 select sequence_position into v_current_pos from private.academy_modules where module_id=p_module_id;
 select sequence_position into v_start_pos from private.academy_modules
 where module_id=(select learning_start_module from private.academy_wallets where user_id=v_user);
 if v_current_pos>v_start_pos then
   select module_id into v_prev_module from private.academy_modules where sequence_position=v_current_pos-1;
   select lesson_count into v_module_count from private.academy_modules where module_id=v_prev_module;
   select count(*) into v_module_done from private.academy_lesson_completions
   where user_id=v_user and module_id=v_prev_module;
   if v_module_done<v_module_count then
     return jsonb_build_object('correct',true,'completed',false,'prerequisite_missing',true);
   end if;
 end if;

 insert into private.academy_lesson_completions(user_id,module_id,lesson_index)
 values(v_user,p_module_id,p_lesson_index) on conflict do nothing;
 get diagnostics v_module_done = row_count;
 v_newly_completed := v_module_done=1;
 if v_newly_completed then
   update private.academy_wallets set total_xp=least(total_xp+30,10000000),
     spendable_xp=least(spendable_xp+30,10000000),updated_at=now()
   where user_id=v_user;
   perform private.touch_academy_activity(v_user);
   select lesson_count into v_module_count from private.academy_modules where module_id=p_module_id;
   select count(*) into v_module_done from private.academy_lesson_completions
   where user_id=v_user and module_id=p_module_id;
   if v_module_done=v_module_count and not (p_module_id=any((select module_rewards from private.academy_wallets where user_id=v_user))) then
     update private.academy_wallets
     set total_xp=least(total_xp+150,10000000),
         spendable_xp=least(spendable_xp+150,10000000),
         module_rewards=array_append(module_rewards,p_module_id),
         updated_at=now()
     where user_id=v_user;
     v_module_completed := true;
   end if;
 end if;
 v_wallet := private.persist_academy_state(v_user);
 return jsonb_build_object('correct',true,'completed',true,'newly_completed',v_newly_completed,
   'module_completed',v_module_completed,'wallet',v_wallet);
end;
$$;

create or replace function private.claim_academy_reward(p_reward_type text,p_event_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_today date := (now() at time zone 'UTC')::date;
 v_points integer;
 v_event_key text;
 v_count integer;
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if p_reward_type='daily_goal' and p_event_id=v_today::text then
   v_points:=20;v_event_key:='daily_goal:'||v_today::text;
 elsif p_reward_type='ear_training' and p_event_id=v_today::text then
   v_points:=20;v_event_key:='ear_training:'||v_today::text;
 elsif p_reward_type='focus_session' and p_event_id=v_today::text then
   v_points:=20;v_event_key:='focus_session:'||v_today::text;
 elsif p_reward_type='practical' and p_event_id ~ '^(0|[1-9]|1[0-9]|2[0-3])-(0|[1-9]|1[0-9])$'
   and exists(select 1 from private.academy_modules m
     where m.module_id=split_part(p_event_id,'-',1)::integer
       and split_part(p_event_id,'-',2)::integer<m.lesson_count) then
   select count(*) into v_count from private.academy_reward_events
   where user_id=v_user and event_type='practical'
     and created_at >= date_trunc('day',now() at time zone 'UTC') at time zone 'UTC';
   if v_count>=3 then raise exception 'Daily practical reward limit reached' using errcode='22023'; end if;
   v_points:=10;v_event_key:='practical:'||v_today::text||':'||p_event_id;
 else
   raise exception 'Invalid reward request' using errcode='22023';
 end if;
 insert into private.academy_reward_events(user_id,event_key,event_type,points)
 values(v_user,v_event_key,p_reward_type,v_points)
 on conflict(user_id,event_key) do nothing;
 get diagnostics v_count = row_count;
 if v_count=1 then
   update private.academy_wallets set total_xp=least(total_xp+v_points,10000000),
     spendable_xp=least(spendable_xp+v_points,10000000),updated_at=now()
   where user_id=v_user;
   perform private.touch_academy_activity(v_user);
   if p_reward_type='daily_goal' then
     update private.academy_wallets set daily_goal_date=v_today,
       daily_goal_reason='Practice goal completed',updated_at=now() where user_id=v_user;
   end if;
 end if;
 return jsonb_build_object('awarded',v_count=1,'points',case when v_count=1 then v_points else 0 end,
   'wallet',private.persist_academy_state(v_user));
end;
$$;

create or replace function private.buy_academy_reward(p_reward_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_cost integer;
 v_purchased text[];
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 v_cost := case p_reward_id
  when 'title-riff' then 150 when 'theme-ocean' then 250 when 'title-songwriter' then 300
  when 'theme-ember' then 350 when 'theme-violet' then 450 when 'title-stage' then 500
  when 'theme-midnight' then 750 when 'title-session' then 800 when 'theme-sunburst' then 1100
  when 'theme-neon' then 1500 when 'title-virtuoso' then 1800 when 'theme-platinum' then 2500
  when 'title-legend' then 3500 else null end;
 if v_cost is null then raise exception 'Unknown reward' using errcode='22023'; end if;
 select purchased_rewards into v_purchased from private.academy_wallets
 where user_id=v_user for update;
 if p_reward_id=any(v_purchased) then
   return jsonb_build_object('purchased',true,'already_owned',true,'wallet',private.persist_academy_state(v_user));
 end if;
 update private.academy_wallets
 set spendable_xp=spendable_xp-v_cost,
     purchased_rewards=array_append(purchased_rewards,p_reward_id),updated_at=now()
 where user_id=v_user and spendable_xp>=v_cost;
 if not found then raise exception 'Not enough spendable XP' using errcode='22023'; end if;
 return jsonb_build_object('purchased',true,'already_owned',false,'wallet',private.persist_academy_state(v_user));
end;
$$;

create or replace function private.set_academy_learning_start(p_module_id integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 if not exists(select 1 from private.academy_modules where module_id=p_module_id) then
   raise exception 'Invalid learning start' using errcode='22023';
 end if;
 update private.academy_wallets set learning_start_module=p_module_id,updated_at=now() where user_id=v_user;
 return private.persist_academy_state(v_user);
end;
$$;

create or replace function private.reset_academy_learning_progress()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 delete from private.academy_lesson_completions where user_id=v_user;
 delete from private.academy_test_attempts where user_id=v_user;
 update private.academy_wallets set module_rewards='{}',updated_at=now() where user_id=v_user;
 return private.persist_academy_state(v_user);
end;
$$;

create or replace function private.reset_academy_stats()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_user uuid := auth.uid();
begin
 if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 update private.academy_wallets set total_xp=0,spendable_xp=0,streak=0,
   last_active_date=null,daily_goal_date=null,daily_goal_reason='',updated_at=now()
 where user_id=v_user;
 delete from private.academy_reward_events where user_id=v_user;
 return private.persist_academy_state(v_user);
end;
$$;

create or replace function private.initialize_academy_wallet()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
 insert into private.academy_wallets(user_id) values(new.id) on conflict(user_id) do nothing;
 return new;
end;
$$;

drop trigger if exists on_auth_user_created_academy_wallet on auth.users;
create trigger on_auth_user_created_academy_wallet after insert on auth.users
for each row execute function private.initialize_academy_wallet();

-- Expose only narrow, authenticated RPC wrappers. The underlying privileged
-- functions live in the non-exposed private schema.
create or replace function public.save_academy_progress(p_state jsonb)
returns jsonb language sql security invoker set search_path=''
as $$ select private.save_academy_progress(p_state); $$;
create or replace function public.load_academy_progress()
returns jsonb language sql security invoker set search_path=''
as $$ select private.load_academy_progress(); $$;
create or replace function public.check_academy_test_answer(p_module_id integer,p_lesson_index integer,p_question_index integer,p_choice_index integer)
returns jsonb language sql security invoker set search_path=''
as $$ select private.check_academy_test_answer(p_module_id,p_lesson_index,p_question_index,p_choice_index); $$;
create or replace function public.claim_academy_reward(p_reward_type text,p_event_id text)
returns jsonb language sql security invoker set search_path=''
as $$ select private.claim_academy_reward(p_reward_type,p_event_id); $$;
create or replace function public.buy_academy_reward(p_reward_id text)
returns jsonb language sql security invoker set search_path=''
as $$ select private.buy_academy_reward(p_reward_id); $$;
create or replace function public.set_academy_learning_start(p_module_id integer)
returns jsonb language sql security invoker set search_path=''
as $$ select private.set_academy_learning_start(p_module_id); $$;
create or replace function public.reset_academy_learning_progress()
returns jsonb language sql security invoker set search_path=''
as $$ select private.reset_academy_learning_progress(); $$;
create or replace function public.reset_academy_stats()
returns jsonb language sql security invoker set search_path=''
as $$ select private.reset_academy_stats(); $$;

revoke all on all tables in schema private from public,anon,authenticated;
grant usage on schema private to authenticated;
grant execute on function private.save_academy_progress(jsonb) to authenticated;
grant execute on function private.load_academy_progress() to authenticated;
grant execute on function private.check_academy_test_answer(integer,integer,integer,integer) to authenticated;
grant execute on function private.claim_academy_reward(text,text) to authenticated;
grant execute on function private.buy_academy_reward(text) to authenticated;
grant execute on function private.set_academy_learning_start(integer) to authenticated;
grant execute on function private.reset_academy_learning_progress() to authenticated;
grant execute on function private.reset_academy_stats() to authenticated;
revoke all on function private.touch_academy_activity(uuid) from public,anon,authenticated;
revoke all on function private.persist_academy_state(uuid) from public,anon,authenticated;
revoke all on function private.initialize_academy_wallet() from public,anon,authenticated;

revoke all on function public.save_academy_progress(jsonb) from public,anon;
revoke all on function public.load_academy_progress() from public,anon;
revoke all on function public.check_academy_test_answer(integer,integer,integer,integer) from public,anon;
revoke all on function public.claim_academy_reward(text,text) from public,anon;
revoke all on function public.buy_academy_reward(text) from public,anon;
revoke all on function public.set_academy_learning_start(integer) from public,anon;
revoke all on function public.reset_academy_learning_progress() from public,anon;
revoke all on function public.reset_academy_stats() from public,anon;
grant execute on function public.save_academy_progress(jsonb) to authenticated;
grant execute on function public.load_academy_progress() to authenticated;
grant execute on function public.check_academy_test_answer(integer,integer,integer,integer) to authenticated;
grant execute on function public.claim_academy_reward(text,text) to authenticated;
grant execute on function public.buy_academy_reward(text) to authenticated;
grant execute on function public.set_academy_learning_start(integer) to authenticated;
grant execute on function public.reset_academy_learning_progress() to authenticated;
grant execute on function public.reset_academy_stats() to authenticated;

-- The client can read its own progress, but cannot directly insert or mutate it.
revoke all privileges on table public.user_progress from anon,authenticated;
grant select on table public.user_progress to authenticated;

alter default privileges for role postgres in schema private revoke all on tables from public,anon,authenticated;
alter default privileges for role postgres in schema private revoke execute on functions from public,anon,authenticated;

commit;
