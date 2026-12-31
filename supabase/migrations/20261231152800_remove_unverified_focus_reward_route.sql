
begin;
do $outer$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.claim_academy_reward(text,text)'::regprocedure);
 v_def := replace(v_def,
$old$ elsif p_reward_type='focus_session' and (case when p_event_id ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then p_event_id::date between v_today-1 and v_today+1 else false end) then
   v_points:=20;v_event_key:='focus_session:'||v_today::text;$old$,
'');
 if position('focus_session' in v_def)>0 then raise exception 'Could not remove unused focus-session reward route'; end if;
 execute v_def;
end $outer$;
commit;
