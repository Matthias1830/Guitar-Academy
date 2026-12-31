
begin;
create table if not exists private.api_rate_limits(
 key_hash text not null check(key_hash ~ '^[a-f0-9]{64}$'),
 bucket_start timestamptz not null,
 request_count integer not null check(request_count>0),
 primary key(key_hash,bucket_start)
);
alter table private.api_rate_limits enable row level security;
create policy deny_api_access on private.api_rate_limits for all to anon,authenticated using(false) with check(false);
revoke all on table private.api_rate_limits from public,anon,authenticated;

create or replace function private.consume_api_rate_limit(p_key_hash text,p_limit integer,p_window_seconds integer)
returns boolean
language plpgsql
security definer
set search_path=''
as $$
declare
 v_start timestamptz;
 v_count integer;
begin
 if coalesce(auth.jwt()->>'role','') <> 'service_role' then
   raise exception 'Service role required' using errcode='42501';
 end if;
 if p_key_hash is null or p_key_hash !~ '^[a-f0-9]{64}$'
    or p_limit is null or p_limit<1 or p_limit>10000
    or p_window_seconds is null or p_window_seconds<1 or p_window_seconds>86400 then
   raise exception 'Invalid rate limit parameters' using errcode='22023';
 end if;
 v_start := to_timestamp(floor(extract(epoch from now())/p_window_seconds)*p_window_seconds);
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext(p_key_hash),pg_catalog.hashtext(v_start::text));
 insert into private.api_rate_limits(key_hash,bucket_start,request_count)
 values(p_key_hash,v_start,1)
 on conflict(key_hash,bucket_start) do update
 set request_count=private.api_rate_limits.request_count+1
 returning request_count into v_count;
 if random()<0.01 then
   delete from private.api_rate_limits where bucket_start < now()-interval '2 days';
 end if;
 return v_count<=p_limit;
end;
$$;

create or replace function public.consume_api_rate_limit(p_key_hash text,p_limit integer,p_window_seconds integer)
returns boolean
language sql
security invoker
set search_path=''
as $$ select private.consume_api_rate_limit(p_key_hash,p_limit,p_window_seconds); $$;

revoke all on function private.consume_api_rate_limit(text,integer,integer) from public,anon,authenticated;
grant usage on schema private to service_role;
grant execute on function private.consume_api_rate_limit(text,integer,integer) to service_role;
revoke all on function public.consume_api_rate_limit(text,integer,integer) from public,anon,authenticated;
grant execute on function public.consume_api_rate_limit(text,integer,integer) to service_role;
commit;
