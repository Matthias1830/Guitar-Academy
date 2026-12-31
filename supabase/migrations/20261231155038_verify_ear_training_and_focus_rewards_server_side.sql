
begin;

create table if not exists private.academy_ear_training_challenges (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  mode text not null check (mode in ('note','interval')),
  questions jsonb not null check (jsonb_typeof(questions)='array' and jsonb_array_length(questions)=10),
  created_at timestamptz not null default now(),
  submitted_at timestamptz,
  score smallint check (score between 0 and 10)
);
alter table private.academy_ear_training_challenges enable row level security;
revoke all on table private.academy_ear_training_challenges from public,anon,authenticated,service_role;

create table if not exists private.academy_focus_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  started_at timestamptz not null default now(),
  completed_at timestamptz
);
create unique index if not exists academy_focus_sessions_one_active_per_user
  on private.academy_focus_sessions(user_id) where completed_at is null;
alter table private.academy_focus_sessions enable row level security;
revoke all on table private.academy_focus_sessions from public,anon,authenticated,service_role;

create or replace function private.start_academy_ear_training(p_mode text)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_notes text[] := array['A3','B3','C4','D4','E4','F4','G4','A4'];
  v_hz numeric[] := array[220,246.94,261.63,293.66,329.63,349.23,392,440];
  v_interval_names text[] := array['Major 2nd','Minor 3rd','Major 3rd','Perfect 4th','Perfect 5th','Octave'];
  v_interval_semitones integer[] := array[2,3,4,5,7,12];
  v_private jsonb := '[]'::jsonb;
  v_public jsonb := '[]'::jsonb;
  v_question jsonb;
  v_public_question jsonb;
  v_choices text[];
  v_answer text;
  v_idx integer;
  v_base integer;
  v_i integer;
  v_id uuid;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  perform private.enforce_user_mfa(v_user);
  if not private.consume_user_rate_limit(v_user,'ear_start',6,60) then
    raise exception 'Too many ear-training rounds. Please wait before trying again.' using errcode='42900';
  end if;
  if p_mode not in ('note','interval') then raise exception 'Invalid ear-training mode' using errcode='22023'; end if;

  delete from private.academy_ear_training_challenges where created_at < now()-interval '2 days';

  for v_i in 1..10 loop
    if p_mode='note' then
      v_idx := floor(random()*array_length(v_notes,1))::integer+1;
      v_answer := v_notes[v_idx];
      select array_agg(x order by random()) into v_choices
      from (
        select u.x from unnest(v_notes) as u(x)
        where u.x<>v_answer order by random() limit 3
      ) picked;
      v_choices := array_append(v_choices,v_answer);
      select array_agg(u.x order by random()) into v_choices from unnest(v_choices) as u(x);
      v_question := jsonb_build_object('targetHz',v_hz[v_idx],'choices',to_jsonb(v_choices),'answer',v_answer);
    else
      v_idx := floor(random()*array_length(v_interval_names,1))::integer+1;
      v_answer := v_interval_names[v_idx];
      v_base := 55+floor(random()*13)::integer;
      select array_agg(u.label order by random()) into v_choices
      from unnest(v_interval_names) as u(label);
      v_question := jsonb_build_object('baseMidi',v_base,'topMidi',v_base+v_interval_semitones[v_idx],
        'choices',to_jsonb(v_choices),'answer',v_answer,'semitones',v_interval_semitones[v_idx]);
    end if;
    v_public_question := v_question - 'answer';
    v_private := v_private || jsonb_build_array(v_question);
    v_public := v_public || jsonb_build_array(v_public_question);
  end loop;

  insert into private.academy_ear_training_challenges(user_id,mode,questions)
  values(v_user,p_mode,v_private) returning id into v_id;
  return jsonb_build_object('challenge_id',v_id,'questions',v_public);
end;
$$;

create or replace function private.submit_academy_ear_training(p_challenge_id uuid,p_answers jsonb)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_questions jsonb;
  v_created timestamptz;
  v_submitted timestamptz;
  v_score integer := 0;
  v_answer text;
  v_today date := (now() at time zone 'UTC')::date;
  v_count integer := 0;
  v_wallet jsonb;
  v_i integer;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  perform private.enforce_user_mfa(v_user);
  if not private.consume_user_rate_limit(v_user,'ear_submit',10,60) then
    raise exception 'Too many ear-training submissions. Please wait before trying again.' using errcode='42900';
  end if;
  if p_challenge_id is null or p_answers is null or jsonb_typeof(p_answers)<>'array'
     or jsonb_array_length(p_answers)<>10 then
    raise exception 'Invalid ear-training submission' using errcode='22023';
  end if;
  select questions,created_at,submitted_at into v_questions,v_created,v_submitted
  from private.academy_ear_training_challenges
  where id=p_challenge_id and user_id=v_user
  for update;
  if not found or v_submitted is not null or v_created < now()-interval '20 minutes' then
    raise exception 'Ear-training challenge is invalid, expired or already submitted' using errcode='22023';
  end if;
  for v_i in 0..9 loop
    v_answer := p_answers->>v_i;
    if v_answer is not null and length(v_answer)<=40
       and v_answer = v_questions->v_i->>'answer' then
      v_score := v_score+1;
    end if;
  end loop;
  update private.academy_ear_training_challenges
    set submitted_at=now(),score=v_score where id=p_challenge_id and user_id=v_user;

  if v_score>=8 then
    insert into private.academy_reward_events(user_id,event_key,event_type,points)
    values(v_user,'ear_training:'||v_today::text,'ear_training',20)
    on conflict(user_id,event_key) do nothing;
    get diagnostics v_count = row_count;
    if v_count=1 then
      update private.academy_wallets
      set total_xp=least(total_xp+20,10000000),
          spendable_xp=least(spendable_xp+20,10000000),updated_at=now()
      where user_id=v_user;
      perform private.touch_academy_activity(v_user);
    end if;
  end if;
  v_wallet := private.persist_academy_state(v_user);
  return jsonb_build_object('score',v_score,'awarded',v_count=1,'points',case when v_count=1 then 20 else 0 end,'wallet',v_wallet);
end;
$$;

create or replace function private.start_academy_focus_session()
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_id uuid;
  v_started timestamptz;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  perform private.enforce_user_mfa(v_user);
  if not private.consume_user_rate_limit(v_user,'focus_start',6,3600) then
    raise exception 'Too many focus sessions. Please try again later.' using errcode='42900';
  end if;
  select id,started_at into v_id,v_started
  from private.academy_focus_sessions
  where user_id=v_user and completed_at is null
  for update;
  if v_id is not null and v_started < now()-interval '2 hours' then
    update private.academy_focus_sessions set completed_at=now() where id=v_id;
    v_id:=null;v_started:=null;
  end if;
  if v_id is null then
    insert into private.academy_focus_sessions(user_id) values(v_user)
    returning id,started_at into v_id,v_started;
  end if;
  return jsonb_build_object('session_id',v_id,'started_at',v_started);
end;
$$;

create or replace function private.complete_academy_focus_session(p_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_started timestamptz;
  v_completed timestamptz;
  v_today date := (now() at time zone 'UTC')::date;
  v_count integer := 0;
  v_wallet jsonb;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  perform private.enforce_user_mfa(v_user);
  if not private.consume_user_rate_limit(v_user,'focus_complete',10,60) then
    raise exception 'Too many focus completion requests. Please wait before trying again.' using errcode='42900';
  end if;
  select started_at,completed_at into v_started,v_completed
  from private.academy_focus_sessions
  where id=p_session_id and user_id=v_user
  for update;
  if not found then raise exception 'Focus session not found' using errcode='22023'; end if;
  if v_completed is null then
    if v_started > now()-interval '15 minutes' then
      raise exception 'The focus session must run for at least 15 minutes.' using errcode='22023';
    end if;
    update private.academy_focus_sessions set completed_at=now()
    where id=p_session_id and user_id=v_user;
    insert into private.academy_reward_events(user_id,event_key,event_type,points)
    values(v_user,'daily_goal:'||v_today::text,'daily_goal',20)
    on conflict(user_id,event_key) do nothing;
    get diagnostics v_count = row_count;
    if v_count=1 then
      update private.academy_wallets
      set total_xp=least(total_xp+20,10000000),
          spendable_xp=least(spendable_xp+20,10000000),
          daily_goal_date=v_today,daily_goal_reason='Completed the 15-minute focus session',
          updated_at=now()
      where user_id=v_user;
      perform private.touch_academy_activity(v_user);
    end if;
  end if;
  v_wallet := private.persist_academy_state(v_user);
  return jsonb_build_object('completed',true,'awarded',v_count=1,'points',case when v_count=1 then 20 else 0 end,'wallet',v_wallet);
end;
$$;

create or replace function private.claim_academy_reward(p_reward_type text,p_event_id text)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_today date := (now() at time zone 'UTC')::date;
  v_points integer;
  v_event_key text;
  v_count integer;
  v_module integer;
  v_lesson integer;
  v_start timestamptz := date_trunc('day',now() at time zone 'UTC') at time zone 'UTC';
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  perform private.enforce_user_mfa(v_user);
  if not private.consume_user_rate_limit(v_user,'claim',30,60) then
    raise exception 'Too many requests. Please wait before trying again.' using errcode='42900';
  end if;
  perform 1 from private.academy_wallets where user_id=v_user for update;

  if p_reward_type='daily_goal' and p_event_id=v_today::text then
    if not exists(select 1 from private.academy_lesson_completions
      where user_id=v_user and completed_at>=v_start)
      and (select count(*) from private.academy_reward_events
        where user_id=v_user and event_type='practical' and created_at>=v_start)<2
      and not exists(select 1 from private.academy_reward_events
        where user_id=v_user and event_type='ear_training' and created_at>=v_start) then
      raise exception 'Complete a verified lesson, two verified practical exercises or an ear-training round first.' using errcode='22023';
    end if;
    v_points:=20;v_event_key:='daily_goal:'||v_today::text;

  elsif p_reward_type='practical' and p_event_id ~ '^(0|[1-9]|1[0-9]|2[0-3])-(0|[1-9]|1[0-9])$' then
    v_module:=split_part(p_event_id,'-',1)::integer;
    v_lesson:=split_part(p_event_id,'-',2)::integer;
    if not exists(select 1 from private.academy_modules
      where module_id=v_module and v_lesson<lesson_count)
      or not exists(select 1 from private.academy_lesson_completions
        where user_id=v_user and module_id=v_module and lesson_index=v_lesson) then
      raise exception 'Pass the lesson mastery test before claiming its practical reward.' using errcode='22023';
    end if;
    select count(*) into v_count from private.academy_reward_events
    where user_id=v_user and event_type='practical' and created_at>=v_start;
    if v_count>=3 then raise exception 'Daily practical reward limit reached' using errcode='22023'; end if;
    v_points:=10;v_event_key:='practical:'||p_event_id;

  else
    raise exception 'Invalid or unverified reward request' using errcode='22023';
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
        daily_goal_reason='Verified practice goal completed',updated_at=now() where user_id=v_user;
    end if;
  end if;
  return jsonb_build_object('awarded',v_count=1,'points',case when v_count=1 then v_points else 0 end,
    'wallet',private.persist_academy_state(v_user));
end;
$$;

-- Revoke default execution and grant only the authenticated RPC entry points.
revoke all on function private.start_academy_ear_training(text) from public,anon,authenticated;
revoke all on function private.submit_academy_ear_training(uuid,jsonb) from public,anon,authenticated;
revoke all on function private.start_academy_focus_session() from public,anon,authenticated;
revoke all on function private.complete_academy_focus_session(uuid) from public,anon,authenticated;
revoke all on function private.claim_academy_reward(text,text) from public,anon,authenticated;
grant execute on function private.start_academy_ear_training(text) to authenticated;
grant execute on function private.submit_academy_ear_training(uuid,jsonb) to authenticated;
grant execute on function private.start_academy_focus_session() to authenticated;
grant execute on function private.complete_academy_focus_session(uuid) to authenticated;
grant execute on function private.claim_academy_reward(text,text) to authenticated;

create or replace function public.start_academy_ear_training(p_mode text)
returns jsonb language sql set search_path=''
as $$ select private.start_academy_ear_training(p_mode); $$;
create or replace function public.submit_academy_ear_training(p_challenge_id uuid,p_answers jsonb)
returns jsonb language sql set search_path=''
as $$ select private.submit_academy_ear_training(p_challenge_id,p_answers); $$;
create or replace function public.start_academy_focus_session()
returns jsonb language sql set search_path=''
as $$ select private.start_academy_focus_session(); $$;
create or replace function public.complete_academy_focus_session(p_session_id uuid)
returns jsonb language sql set search_path=''
as $$ select private.complete_academy_focus_session(p_session_id); $$;

revoke all on function public.start_academy_ear_training(text) from public,anon;
revoke all on function public.submit_academy_ear_training(uuid,jsonb) from public,anon;
revoke all on function public.start_academy_focus_session() from public,anon;
revoke all on function public.complete_academy_focus_session(uuid) from public,anon;
grant execute on function public.start_academy_ear_training(text) to authenticated;
grant execute on function public.submit_academy_ear_training(uuid,jsonb) to authenticated;
grant execute on function public.start_academy_focus_session() to authenticated;
grant execute on function public.complete_academy_focus_session(uuid) to authenticated;

commit;
