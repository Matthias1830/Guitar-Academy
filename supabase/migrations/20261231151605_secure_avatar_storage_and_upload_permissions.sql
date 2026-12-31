
begin;
update storage.buckets
set public=false
where id='avatars';

drop policy if exists "Users can upload their own avatar" on storage.objects;
drop policy if exists "Users can update their own avatar" on storage.objects;
drop policy if exists "Public profile avatars are visible" on storage.objects;
create policy "Public profile avatars are visible"
on storage.objects for select to anon,authenticated
using (
 bucket_id='avatars'
 and exists(
   select 1 from public.profiles p
   where p.avatar_path=storage.objects.name and p.visibility='public'
 )
);

revoke update(avatar_path) on table public.profiles from authenticated;
commit;
