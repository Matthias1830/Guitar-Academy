
begin;
revoke execute on all functions in schema private from public, anon, authenticated;

grant execute on function private.save_academy_progress(jsonb) to authenticated;
grant execute on function private.load_academy_progress() to authenticated;
grant execute on function private.check_academy_test_answer(integer,integer,integer,integer) to authenticated;
grant execute on function private.claim_academy_reward(text,text) to authenticated;
grant execute on function private.buy_academy_reward(text) to authenticated;
grant execute on function private.set_academy_learning_start(integer) to authenticated;
grant execute on function private.reset_academy_learning_progress() to authenticated;
grant execute on function private.reset_academy_stats() to authenticated;
grant execute on function private.user_has_verified_mfa(uuid) to authenticated;

alter default privileges for role postgres in schema private
  revoke execute on functions from public, anon, authenticated;
commit;
