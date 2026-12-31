
begin;
insert into private.academy_reward_events(user_id,event_key,event_type,points)
select user_id,'lesson:'||module_id::text||'-'||lesson_index::text,'lesson',30
from private.academy_lesson_completions
on conflict(user_id,event_key) do nothing;
insert into private.academy_reward_events(user_id,event_key,event_type,points)
select w.user_id,'module:'||m.module_id::text,'module',150
from private.academy_wallets w
cross join lateral unnest(w.module_rewards) as m(module_id)
on conflict(user_id,event_key) do nothing;

do $outer$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.check_academy_test_answer(integer,integer,integer,integer)'::regprocedure);
 v_def := replace(v_def,' v_wallet jsonb;',' v_wallet jsonb;'||chr(10)||' v_reward_count integer;');
 v_def := replace(v_def,
$old$if v_newly_completed then
   update private.academy_wallets set total_xp=least(total_xp+30,10000000),
     spendable_xp=least(spendable_xp+30,10000000),updated_at=now()
   where user_id=v_user;
   perform private.touch_academy_activity(v_user);$old$,
$new$if v_newly_completed then
   insert into private.academy_reward_events(user_id,event_key,event_type,points)
   values(v_user,'lesson:'||p_module_id::text||'-'||p_lesson_index::text,'lesson',30)
   on conflict(user_id,event_key) do nothing;
   get diagnostics v_reward_count = row_count;
   if v_reward_count=1 then
     update private.academy_wallets set total_xp=least(total_xp+30,10000000),
       spendable_xp=least(spendable_xp+30,10000000),updated_at=now()
     where user_id=v_user;
   end if;
   perform private.touch_academy_activity(v_user);$new$);
 v_def := replace(v_def,
$old$if v_module_done=v_module_count and not (p_module_id=any((select module_rewards from private.academy_wallets where user_id=v_user))) then
     update private.academy_wallets
     set total_xp=least(total_xp+150,10000000),
         spendable_xp=least(spendable_xp+150,10000000),
         module_rewards=array_append(module_rewards,p_module_id),
         updated_at=now()
     where user_id=v_user;
     v_module_completed := true;
   end if;$old$,
$new$if v_module_done=v_module_count then
     insert into private.academy_reward_events(user_id,event_key,event_type,points)
     values(v_user,'module:'||p_module_id::text,'module',150)
     on conflict(user_id,event_key) do nothing;
     get diagnostics v_reward_count = row_count;
     if v_reward_count=1 then
       update private.academy_wallets
       set total_xp=least(total_xp+150,10000000),
           spendable_xp=least(spendable_xp+150,10000000),
           module_rewards=array_append(module_rewards,p_module_id),
           updated_at=now()
       where user_id=v_user;
       v_module_completed := true;
     end if;
   end if;$new$);
 if position('v_reward_count integer' in v_def)=0 or position('lesson:' in v_def)=0 or position('module:' in v_def)=0 then
   raise exception 'Could not safely harden lesson reward idempotency';
 end if;
 execute v_def;

 v_def := pg_get_functiondef('private.reset_academy_learning_progress()'::regprocedure);
 v_def := replace(v_def,
   ' update private.academy_wallets set module_rewards=''{}'',updated_at=now() where user_id=v_user;',
   ' update private.academy_wallets set updated_at=now() where user_id=v_user;');
 execute v_def;

 v_def := pg_get_functiondef('private.reset_academy_stats()'::regprocedure);
 v_def := replace(v_def,
   ' delete from private.academy_reward_events where user_id=v_user;',
   ' -- Keep the one-time reward ledger so reset cannot reissue rewards.');
 execute v_def;
end $outer$;
commit;
