
begin;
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
    if v_started < now()-interval '2 hours' then
      raise exception 'The focus session expired. Start a new focus session.' using errcode='22023';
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
commit;
