
begin;
drop policy if exists deny_client_access on private.academy_ear_training_challenges;
create policy deny_client_access on private.academy_ear_training_challenges
  as restrictive for all to anon,authenticated
  using (false) with check (false);
drop policy if exists deny_client_access on private.academy_focus_sessions;
create policy deny_client_access on private.academy_focus_sessions
  as restrictive for all to anon,authenticated
  using (false) with check (false);
commit;
