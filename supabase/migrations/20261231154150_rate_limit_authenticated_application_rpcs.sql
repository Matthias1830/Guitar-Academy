
begin;

do $outer$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.consume_api_rate_limit(text,integer,integer)'::regprocedure);
 v_def := replace(v_def,
   'if coalesce(auth.jwt()->>''role'','''') <> ''service_role'' then',
   'if coalesce(auth.jwt()->>''role'','''') <> ''service_role'' and current_user <> ''postgres'' then');
 if position('current_user <> ''postgres''' in v_def)=0 then
   raise exception 'Could not permit trusted nested rate-limit calls';
 end if;
 execute v_def;
end $outer$;

create or replace function private.consume_user_rate_limit(
 p_user_id uuid,p_action text,p_limit integer,p_window_seconds integer
)
returns boolean
language plpgsql
security definer
set search_path=''
as $$
declare v_hash text;
begin
 if p_user_id is null or auth.uid() is distinct from p_user_id then
   raise exception 'Authentication required' using errcode='28000';
 end if;
 if p_action is null or p_action !~ '^[a-z_]{1,32}$' then
   raise exception 'Invalid rate limit action' using errcode='22023';
 end if;
 v_hash := pg_catalog.encode(
   extensions.digest(pg_catalog.convert_to('academy-user:'||p_user_id::text||':'||p_action,'UTF8'),'sha256'),
   'hex'
 );
 return private.consume_api_rate_limit(v_hash,p_limit,p_window_seconds);
end;
$$;
revoke all on function private.consume_user_rate_limit(uuid,text,integer,integer) from public,anon,authenticated;

do $outer$
declare v_def text; v_sig text; v_action text; v_limit integer; v_names text[] := array[
 'private.save_academy_progress(jsonb)',
 'private.load_academy_progress()',
 'private.check_academy_test_answer(integer,integer,integer,integer)',
 'private.claim_academy_reward(text,text)',
 'private.buy_academy_reward(text)',
 'private.set_academy_learning_start(integer)',
 'private.reset_academy_learning_progress()',
 'private.reset_academy_stats()'
];
begin
 foreach v_sig in array v_names loop
  v_def := pg_get_functiondef(v_sig::regprocedure);
  if v_sig like 'private.save_academy_progress%' then v_action:='save';v_limit:=120;
  elsif v_sig like 'private.load_academy_progress%' then v_action:='load';v_limit:=120;
  elsif v_sig like 'private.check_academy_test_answer%' then v_action:='test';v_limit:=120;
  elsif v_sig like 'private.claim_academy_reward%' then v_action:='claim';v_limit:=30;
  elsif v_sig like 'private.buy_academy_reward%' then v_action:='purchase';v_limit:=10;
  elsif v_sig like 'private.set_academy_learning_start%' then v_action:='placement';v_limit:=10;
  elsif v_sig like 'private.reset_academy_learning_progress%' then v_action:='reset_progress';v_limit:=2;
  else v_action:='reset_stats';v_limit:=2;
  end if;
  if position('private.consume_user_rate_limit(v_user' in v_def)=0 then
   v_def := replace(v_def,
     'perform private.enforce_user_mfa(v_user);',
     'perform private.enforce_user_mfa(v_user);'||chr(10)||
     'if not private.consume_user_rate_limit(v_user,'''||v_action||''','||v_limit||',60) then raise exception ''Too many requests. Please wait before trying again.'' using errcode=''42900''; end if;');
  end if;
  if position('private.consume_user_rate_limit(v_user' in v_def)=0 then
   raise exception 'Could not add user rate limit to %',v_sig;
  end if;
  execute v_def;
 end loop;
end $outer$;

commit;
