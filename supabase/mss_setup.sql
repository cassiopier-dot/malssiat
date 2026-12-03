-- 말씨앗 기기 동기화 — Supabase SQL Editor에 통째로 붙여 넣고 Run 한 번만 실행하세요.
create table if not exists public.mss_family(
  code text primary key check (char_length(code) between 12 and 40),
  state jsonb not null,
  rev bigint not null default 1,
  updated_at timestamptz not null default now()
);
alter table public.mss_family enable row level security;
revoke all on public.mss_family from anon, authenticated;

create or replace function public.mss_pull(p_code text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.mss_family;
begin
  if p_code is null or char_length(p_code) < 12 then return jsonb_build_object('ok',false,'err','code'); end if;
  select * into r from public.mss_family where code=p_code;
  if not found then return jsonb_build_object('ok',true,'rev',0,'state',null); end if;
  return jsonb_build_object('ok',true,'rev',r.rev,'state',r.state);
end $$;

create or replace function public.mss_push(p_code text, p_state jsonb, p_base bigint)
returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.mss_family;
begin
  if p_code is null or char_length(p_code) < 12 then return jsonb_build_object('ok',false,'err','code'); end if;
  if p_state is null or jsonb_typeof(p_state)<>'object' or octet_length(p_state::text) > 400000 then return jsonb_build_object('ok',false,'err','state'); end if;
  select * into r from public.mss_family where code=p_code for update;
  if not found then
    if coalesce(p_base,0) <> 0 then return jsonb_build_object('ok',false,'err','nofam'); end if;
    insert into public.mss_family(code,state,rev) values (p_code,p_state,1);
    return jsonb_build_object('ok',true,'rev',1);
  end if;
  if r.rev <> coalesce(p_base,0) then
    return jsonb_build_object('ok',false,'err','conflict','rev',r.rev,'state',r.state);
  end if;
  update public.mss_family set state=p_state, rev=r.rev+1, updated_at=now() where code=p_code;
  return jsonb_build_object('ok',true,'rev',r.rev+1);
end $$;

revoke all on function public.mss_pull(text) from public;
revoke all on function public.mss_push(text,jsonb,bigint) from public;
grant execute on function public.mss_pull(text) to anon, authenticated;
grant execute on function public.mss_push(text,jsonb,bigint) to anon, authenticated;
