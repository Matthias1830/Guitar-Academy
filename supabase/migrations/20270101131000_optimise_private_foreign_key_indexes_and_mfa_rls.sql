-- Performance-only indexes and init-plan-safe MFA RLS checks.
-- Existing policy predicates and access decisions are preserved.
create index if not exists academy_ear_training_challenges_user_id_idx
  on private.academy_ear_training_challenges (user_id);

create index if not exists academy_lesson_completions_module_id_idx
  on private.academy_lesson_completions (module_id);

create index if not exists academy_test_attempts_module_lesson_question_idx
  on private.academy_test_attempts (module_id, lesson_index, question_index);

create index if not exists academy_wallets_learning_start_module_idx
  on private.academy_wallets (learning_start_module);

drop policy if exists require_aal2_for_mfa_profiles on public.profiles;
create policy require_aal2_for_mfa_profiles
  on public.profiles
  as restrictive
  for all
  to authenticated
  using (
    not (select private.user_has_verified_mfa((select auth.uid())))
    or coalesce((select auth.jwt()) ->> 'aal', 'aal1') = 'aal2'
  )
  with check (
    not (select private.user_has_verified_mfa((select auth.uid())))
    or coalesce((select auth.jwt()) ->> 'aal', 'aal1') = 'aal2'
  );

drop policy if exists require_aal2_for_mfa_progress on public.user_progress;
create policy require_aal2_for_mfa_progress
  on public.user_progress
  as restrictive
  for all
  to authenticated
  using (
    not (select private.user_has_verified_mfa((select auth.uid())))
    or coalesce((select auth.jwt()) ->> 'aal', 'aal1') = 'aal2'
  )
  with check (
    not (select private.user_has_verified_mfa((select auth.uid())))
    or coalesce((select auth.jwt()) ->> 'aal', 'aal1') = 'aal2'
  );
