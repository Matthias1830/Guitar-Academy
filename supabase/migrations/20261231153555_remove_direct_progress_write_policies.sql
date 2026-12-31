
begin;
drop policy if exists "Users can create their own progress" on public.user_progress;
drop policy if exists "Users can update their own progress" on public.user_progress;
commit;
