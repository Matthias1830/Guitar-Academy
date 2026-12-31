
begin;

create or replace function private.user_has_verified_mfa(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path=''
as $$
 select p_user_id is not null
   and p_user_id=auth.uid()
   and exists(
     select 1 from auth.mfa_factors f
     where f.user_id=p_user_id and f.factor_type='totp' and f.status='verified'
   );
$$;

create or replace function private.enforce_user_mfa(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path=''
as $$
begin
 if p_user_id is null or auth.uid() is distinct from p_user_id then
   raise exception 'Authentication required' using errcode='28000';
 end if;
 if private.user_has_verified_mfa(p_user_id)
    and coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
   raise exception 'Two-factor verification required' using errcode='42501';
 end if;
end;
$$;

revoke all on function private.user_has_verified_mfa(uuid) from public,anon;
revoke all on function private.enforce_user_mfa(uuid) from public,anon,authenticated;
grant execute on function private.user_has_verified_mfa(uuid) to authenticated;

create or replace function public.user_mfa_required()
returns boolean
language sql
security invoker
set search_path=''
as $$ select private.user_has_verified_mfa(auth.uid()); $$;
revoke all on function public.user_mfa_required() from public,anon;
grant execute on function public.user_mfa_required() to authenticated;

drop policy if exists require_aal2_for_mfa_profiles on public.profiles;
create policy require_aal2_for_mfa_profiles on public.profiles
as restrictive for all to authenticated
using (not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2')
with check (not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2');

drop policy if exists require_aal2_for_mfa_progress on public.user_progress;
create policy require_aal2_for_mfa_progress on public.user_progress
as restrictive for all to authenticated
using (not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2')
with check (not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2');

drop policy if exists require_aal2_for_mfa_avatars on storage.objects;
create policy require_aal2_for_mfa_avatars on storage.objects
as restrictive for all to authenticated
using (bucket_id<>'avatars' or not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2')
with check (bucket_id<>'avatars' or not private.user_has_verified_mfa(auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')='aal2');

do $outer$
declare v_def text; v_sig text; v_names text[] := array[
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
  if position('private.enforce_user_mfa(v_user)' in v_def)=0 then
   v_def := replace(v_def,
$old$if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;$old$,
$new$if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
 perform private.enforce_user_mfa(v_user);$new$);
  end if;
  if position('private.enforce_user_mfa(v_user)' in v_def)=0 then
   raise exception 'Could not add MFA enforcement to %',v_sig;
  end if;
  execute v_def;
 end loop;
end $outer$;

commit;
