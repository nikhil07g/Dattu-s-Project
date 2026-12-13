-- DELOS Phase 1 schema plus isolated Phase 2 community tables.
create extension if not exists pgcrypto;

create type public.task_status as enum ('OPEN','AWAITING_PAYMENT','IN_PROGRESS','DELIVERED','APPROVED','COMPLETED','CANCELLED','DISPUTED');
create type public.application_status as enum ('PENDING','ACCEPTED','REJECTED','WITHDRAWN');
create type public.payment_status as enum ('PENDING','VERIFIED','REJECTED');
create type public.payout_status as enum ('PENDING','PROCESSING','PROCESSED','FAILED');
create type public.dispute_status as enum ('OPEN','UNDER_REVIEW','RESOLVED','REJECTED');

create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null default '', avatar_url text, bio text, education_summary text,
 startup_name text, startup_description text, location text,
 is_admin boolean not null default false, is_suspended boolean not null default false,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create function public.protect_profile_privileges() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if (new.is_admin is distinct from old.is_admin or new.is_suspended is distinct from old.is_suspended)
   and auth.uid() is not null and not public.is_admin() then
   raise exception 'Permission denied';
 end if;
 new.updated_at=now(); return new;
end $$;
create function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles where id=auth.uid() and is_admin=true and is_suspended=false)
$$;
create trigger profiles_protect before update on public.profiles for each row execute function public.protect_profile_privileges();
create function public.create_profile_for_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''));
 insert into public.profile_private(user_id,phone) values(new.id,new.raw_user_meta_data->>'phone');
 return new;
end $$;
create trigger auth_user_profile after insert on auth.users for each row execute function public.create_profile_for_user();
create table public.profile_private (user_id uuid primary key references profiles(id) on delete cascade, phone text, created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table public.education (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade, institution text not null, degree text, field text, start_year int, end_year int, created_at timestamptz not null default now());
create table public.work_experience (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade, company text not null, title text not null, description text, start_date date, end_date date, created_at timestamptz not null default now());
create table public.skills (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade, name text not null, created_at timestamptz not null default now(), unique(user_id,name));
create table public.portfolio_items (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade, title text not null, description text, project_url text, image_path text, created_at timestamptz not null default now());
create table public.tasks (
 id uuid primary key default gen_random_uuid(), poster_id uuid not null references profiles(id), title text not null check(char_length(title) between 8 and 140), description text not null check(char_length(description) between 30 and 10000), category text not null, budget_inr integer not null check(budget_inr between 1 and 10000000), deadline date, work_reference_type text not null check(work_reference_type in ('PAST_SAMPLE','SHORT_DEMO')), status public.task_status not null default 'OPEN', created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index tasks_browse_idx on public.tasks(status,category,created_at desc);
create index tasks_budget_idx on public.tasks(status,budget_inr);
create function public.guard_task_updates() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if new.poster_id is distinct from old.poster_id then raise exception 'Task ownership cannot be changed'; end if;
 if new.status is distinct from old.status and not public.is_admin() then
   if not (old.status='OPEN' and new.status='CANCELLED' and old.poster_id=auth.uid())
      and not (old.status='OPEN' and new.status='AWAITING_PAYMENT' and exists(select 1 from public.applications a where a.task_id=old.id and a.status='ACCEPTED')) then
     raise exception 'This task status transition is not allowed';
   end if;
 end if;
 new.updated_at=now(); return new;
end $$;
create trigger tasks_guard before update on public.tasks for each row execute function public.guard_task_updates();
create table public.task_skills (task_id uuid not null references tasks(id) on delete cascade, skill text not null, primary key(task_id,skill));
create table public.applications (id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id) on delete cascade, applicant_id uuid not null references profiles(id), proposal text not null check(char_length(proposal) between 30 and 5000), proposed_price_inr integer not null check(proposed_price_inr>0), delivery_days integer not null check(delivery_days between 1 and 365), work_reference_url text, status public.application_status not null default 'PENDING', created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(task_id,applicant_id));
create index applications_task_idx on public.applications(task_id,status,created_at);
create unique index one_accepted_application_per_task on public.applications(task_id) where status='ACCEPTED';
create table public.payments (id uuid primary key default gen_random_uuid(), task_id uuid not null unique references tasks(id), payer_id uuid not null references profiles(id), amount_inr integer not null check(amount_inr>0), utr text not null, proof_path text not null, status public.payment_status not null default 'PENDING', reviewed_by uuid references profiles(id), reviewed_at timestamptz, admin_note text, created_at timestamptz not null default now());
create table public.payouts (id uuid primary key default gen_random_uuid(), task_id uuid not null unique references tasks(id), payee_id uuid not null references profiles(id), gross_inr integer not null check(gross_inr>0), commission_rate numeric(5,2) not null check(commission_rate between 0 and 50), commission_inr integer not null check(commission_inr>=0), net_inr integer not null check(net_inr>=0), status public.payout_status not null default 'PENDING', payout_reference text, processed_by uuid references profiles(id), processed_at timestamptz, created_at timestamptz not null default now());
create table public.task_deliveries (id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id) on delete cascade, freelancer_id uuid not null references profiles(id), submission_note text not null, file_paths text[] not null default '{}', revision_requested boolean not null default false, created_at timestamptz not null default now());
create table public.conversations (id uuid primary key default gen_random_uuid(), task_id uuid references tasks(id), participant_one uuid not null references profiles(id), participant_two uuid not null references profiles(id), created_at timestamptz not null default now(), check(participant_one<>participant_two), unique(task_id,participant_one,participant_two));
create table public.messages (id uuid primary key default gen_random_uuid(), conversation_id uuid not null references conversations(id) on delete cascade, sender_id uuid not null references profiles(id), body text not null check(char_length(body) between 1 and 5000), read_at timestamptz, created_at timestamptz not null default now());
create index messages_conversation_idx on public.messages(conversation_id,created_at desc);
create table public.service_packages (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id), title text not null, description text not null, price_inr integer not null check(price_inr>0), delivery_days int not null check(delivery_days>0), is_active boolean not null default true, created_at timestamptz not null default now());
create table public.reviews (id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id), reviewer_id uuid not null references profiles(id), reviewee_id uuid not null references profiles(id), rating int not null check(rating between 1 and 5), body text, created_at timestamptz not null default now(), unique(task_id,reviewer_id), check(reviewer_id<>reviewee_id));
create table public.notifications (id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade, kind text not null, title text not null, body text not null, href text, read_at timestamptz, created_at timestamptz not null default now());
create index notifications_user_idx on public.notifications(user_id,created_at desc);
create table public.reports (id uuid primary key default gen_random_uuid(), reporter_id uuid not null references profiles(id), target_type text not null check(target_type in ('USER','TASK','APPLICATION','MESSAGE','POST','COMMENT')), target_id uuid not null, reason text not null, details text, status text not null default 'OPEN' check(status in ('OPEN','REVIEWED','ACTIONED','DISMISSED')), reviewed_by uuid references profiles(id), created_at timestamptz not null default now());
create table public.disputes (id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id), reporter_id uuid not null references profiles(id), reason text not null, description text not null, evidence_paths text[] not null default '{}', status public.dispute_status not null default 'OPEN', admin_notes text, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.dispute_history (id uuid primary key default gen_random_uuid(), dispute_id uuid not null references disputes(id) on delete cascade, actor_id uuid not null references profiles(id), status public.dispute_status not null, note text, created_at timestamptz not null default now());
create table public.platform_settings (key text primary key, value jsonb not null, updated_by uuid references profiles(id), updated_at timestamptz not null default now());
insert into public.platform_settings(key,value) values ('commission_percent','10'::jsonb) on conflict do nothing;
create table public.admin_activity_logs (id uuid primary key default gen_random_uuid(), admin_id uuid not null references profiles(id), action text not null, target_type text not null, target_id uuid, metadata jsonb not null default '{}', created_at timestamptz not null default now());

-- Phase 2: separated community schema, ready for later UI rollout.
create table public.channels (id uuid primary key default gen_random_uuid(), slug text not null unique, name text not null, created_at timestamptz not null default now());
insert into public.channels(slug,name) values ('funding','Funding'),('marketing','Marketing'),('hiring','Hiring'),('tech','Tech'),('design','Design'),('sales','Sales'),('wins','Wins'),('questions','Questions'),('open-talk','Open Talk') on conflict do nothing;
create table public.posts (id uuid primary key default gen_random_uuid(), author_id uuid not null references profiles(id), channel_id uuid references channels(id), body text not null check(char_length(body) between 1 and 1500), hidden_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.post_images (id uuid primary key default gen_random_uuid(), post_id uuid not null references posts(id) on delete cascade, storage_path text not null, position smallint not null check(position between 1 and 4), unique(post_id,position));
create table public.comments (id uuid primary key default gen_random_uuid(), post_id uuid not null references posts(id) on delete cascade, author_id uuid not null references profiles(id), body text not null check(char_length(body) between 1 and 1500), hidden_at timestamptz, created_at timestamptz not null default now());
create table public.likes (user_id uuid not null references profiles(id) on delete cascade, post_id uuid not null references posts(id) on delete cascade, created_at timestamptz not null default now(), primary key(user_id,post_id));
create table public.follows (follower_id uuid not null references profiles(id) on delete cascade, followed_id uuid not null references profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key(follower_id,followed_id), check(follower_id<>followed_id));
create table public.startup_news (id uuid primary key default gen_random_uuid(), author_id uuid not null references profiles(id), title text not null, summary text not null, source text not null, link text not null, published_at timestamptz not null default now(), created_at timestamptz not null default now());

-- Enable RLS everywhere. Public marketplace reads expose only open task records.
do $$ declare t text; begin foreach t in array array['profiles','profile_private','education','work_experience','skills','portfolio_items','tasks','task_skills','applications','payments','payouts','task_deliveries','conversations','messages','service_packages','reviews','notifications','reports','disputes','dispute_history','platform_settings','admin_activity_logs','channels','posts','post_images','comments','likes','follows','startup_news'] loop execute format('alter table public.%I enable row level security',t); end loop; end $$;
create policy "profile public read" on profiles for select using (true);
create policy "profile owner update" on profiles for update using (auth.uid()=id or public.is_admin()) with check (auth.uid()=id or public.is_admin());
create policy "private profile owner read" on profile_private for select using (user_id=auth.uid() or public.is_admin());
create policy "private profile owner manage" on profile_private for all using (user_id=auth.uid() or public.is_admin()) with check (user_id=auth.uid() or public.is_admin());
create policy "education public read" on education for select using (true);
create policy "education owner manage" on education for all using (auth.uid()=user_id or public.is_admin()) with check (auth.uid()=user_id or public.is_admin());
create policy "experience public read" on work_experience for select using (true);
create policy "experience owner manage" on work_experience for all using (auth.uid()=user_id or public.is_admin()) with check (auth.uid()=user_id or public.is_admin());
create policy "skills public read" on skills for select using (true);
create policy "skills owner manage" on skills for all using (auth.uid()=user_id or public.is_admin()) with check (auth.uid()=user_id or public.is_admin());
create policy "portfolio public read" on portfolio_items for select using (true);
create policy "portfolio owner manage" on portfolio_items for all using (auth.uid()=user_id or public.is_admin()) with check (auth.uid()=user_id or public.is_admin());
create policy "open tasks public read" on tasks for select using (status='OPEN' or poster_id=auth.uid() or public.is_admin());
create policy "poster create task" on tasks for insert with check (poster_id=auth.uid());
create policy "poster update task" on tasks for update using (poster_id=auth.uid() or public.is_admin()) with check (poster_id=auth.uid() or public.is_admin());
create policy "task skills public read" on task_skills for select using (exists(select 1 from tasks t where t.id=task_id and (t.status='OPEN' or t.poster_id=auth.uid() or public.is_admin())));
create policy "poster manage task skills" on task_skills for all using (exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid())) with check (exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()));
create policy "applications visible to parties" on applications for select using (applicant_id=auth.uid() or exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()) or public.is_admin());
create policy "apply to open task" on applications for insert with check (applicant_id=auth.uid() and exists(select 1 from tasks t where t.id=task_id and t.status='OPEN' and t.poster_id<>auth.uid()));
create policy "applicant withdraw" on applications for update using (applicant_id=auth.uid() and status='PENDING') with check (applicant_id=auth.uid() and status='WITHDRAWN');
create policy "poster choose applicant" on applications for update using (exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()) or public.is_admin()) with check (exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()) or public.is_admin());
create policy "payments parties read" on payments for select using (payer_id=auth.uid() or public.is_admin() or exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()));
create policy "payer submit payment" on payments for insert with check (payer_id=auth.uid() and exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid() and t.status='AWAITING_PAYMENT'));
create policy "admin update payments" on payments for update using (public.is_admin()) with check (public.is_admin());
create policy "payout parties read" on payouts for select using (payee_id=auth.uid() or public.is_admin());
create policy "admin manage payouts" on payouts for all using (public.is_admin()) with check (public.is_admin());
create policy "delivery parties read" on task_deliveries for select using (freelancer_id=auth.uid() or public.is_admin() or exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()));
create policy "assigned freelancer submit" on task_deliveries for insert with check (freelancer_id=auth.uid() and exists(select 1 from applications a where a.task_id=task_id and a.applicant_id=auth.uid() and a.status='ACCEPTED'));
create policy "conversation parties read" on conversations for select using (auth.uid() in (participant_one,participant_two) or public.is_admin());
create policy "conversation participants create" on conversations for insert with check (auth.uid() in (participant_one,participant_two));
create policy "message parties read" on messages for select using (exists(select 1 from conversations c where c.id=conversation_id and auth.uid() in (c.participant_one,c.participant_two)) or public.is_admin());
create policy "conversation member send" on messages for insert with check (sender_id=auth.uid() and exists(select 1 from conversations c where c.id=conversation_id and auth.uid() in (c.participant_one,c.participant_two)));
create policy "services public read" on service_packages for select using (is_active or user_id=auth.uid() or public.is_admin());
create policy "service owner manage" on service_packages for all using (user_id=auth.uid() or public.is_admin()) with check (user_id=auth.uid() or public.is_admin());
create policy "reviews public read" on reviews for select using (true);
create policy "task parties review" on reviews for insert with check (reviewer_id=auth.uid() and exists(select 1 from tasks t where t.id=task_id and t.status='COMPLETED' and auth.uid() in (t.poster_id,(select applicant_id from applications where task_id=t.id and status='ACCEPTED'))));
create policy "notifications own read" on notifications for select using (user_id=auth.uid() or public.is_admin());
create policy "notifications own update" on notifications for update using (user_id=auth.uid()) with check (user_id=auth.uid());
create policy "reports own create" on reports for insert with check (reporter_id=auth.uid());
create policy "reports parties admin read" on reports for select using (reporter_id=auth.uid() or public.is_admin());
create policy "admin reports update" on reports for update using (public.is_admin()) with check (public.is_admin());
create policy "dispute parties read" on disputes for select using (reporter_id=auth.uid() or exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()) or exists(select 1 from applications a where a.task_id=task_id and a.applicant_id=auth.uid() and a.status='ACCEPTED') or public.is_admin());
create policy "task parties create dispute" on disputes for insert with check (reporter_id=auth.uid() and (exists(select 1 from tasks t where t.id=task_id and t.poster_id=auth.uid()) or exists(select 1 from applications a where a.task_id=task_id and a.applicant_id=auth.uid() and a.status='ACCEPTED')));
create policy "admin update disputes" on disputes for update using (public.is_admin()) with check (public.is_admin());
create policy "dispute history parties read" on dispute_history for select using (exists(select 1 from disputes d where d.id=dispute_id and (d.reporter_id=auth.uid() or public.is_admin())));
create policy "admin append dispute history" on dispute_history for insert with check (actor_id=auth.uid() and public.is_admin());
create policy "settings public read" on platform_settings for select using (key='commission_percent' or public.is_admin());
create policy "admin settings manage" on platform_settings for all using (public.is_admin()) with check (public.is_admin());
create policy "admin logs read" on admin_activity_logs for select using (public.is_admin());
create policy "admin logs create" on admin_activity_logs for insert with check (admin_id=auth.uid() and public.is_admin());
create policy "channels public read" on channels for select using (true);
create policy "visible posts read" on posts for select using (hidden_at is null or author_id=auth.uid() or public.is_admin());
create policy "own posts manage" on posts for all using (author_id=auth.uid() or public.is_admin()) with check (author_id=auth.uid() or public.is_admin());
create policy "post images public read" on post_images for select using (exists(select 1 from posts p where p.id=post_id and p.hidden_at is null));
create policy "post author images manage" on post_images for all using (exists(select 1 from posts p where p.id=post_id and p.author_id=auth.uid())) with check (exists(select 1 from posts p where p.id=post_id and p.author_id=auth.uid()));
create policy "visible comments read" on comments for select using (hidden_at is null or author_id=auth.uid() or public.is_admin());
create policy "own comments manage" on comments for all using (author_id=auth.uid() or public.is_admin()) with check (author_id=auth.uid() or public.is_admin());
create policy "likes public read" on likes for select using (true);
create policy "own likes manage" on likes for all using (user_id=auth.uid()) with check (user_id=auth.uid());
create policy "follows public read" on follows for select using (true);
create policy "own follows manage" on follows for all using (follower_id=auth.uid()) with check (follower_id=auth.uid());
create policy "news public read" on startup_news for select using (true);
create policy "admin news manage" on startup_news for all using (public.is_admin()) with check (public.is_admin());

-- Application status transition protects the single hire workflow and task state.
create function public.sync_accepted_application() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if new.status='ACCEPTED' and old.status is distinct from 'ACCEPTED' then
   update public.tasks set status='AWAITING_PAYMENT',updated_at=now() where id=new.task_id and status='OPEN';
   if not found then raise exception 'Task is no longer open'; end if;
   update public.applications set status='REJECTED',updated_at=now() where task_id=new.task_id and id<>new.id and status='PENDING';
 end if;
 return new;
end $$;
create trigger application_acceptance after update of status on public.applications for each row execute function public.sync_accepted_application();

