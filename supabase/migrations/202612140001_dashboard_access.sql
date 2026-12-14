-- Allow an applicant to read the task they applied to without exposing all non-open tasks.
create or replace function public.has_task_application(p_task_id uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.applications where task_id=p_task_id and applicant_id=auth.uid())
$$;
revoke all on function public.has_task_application(uuid) from public;
grant execute on function public.has_task_application(uuid) to authenticated;

drop policy if exists "open tasks public read" on public.tasks;
create policy "open tasks and parties read" on public.tasks for select
 using (status='OPEN' or poster_id=auth.uid() or public.has_task_application(id) or public.is_admin());

-- Conversations can only be opened between the poster and hired applicant for a task.
create or replace function public.can_open_task_conversation(p_task_id uuid,p_other_user uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(
   select 1 from public.tasks t join public.applications a on a.task_id=t.id
   where t.id=p_task_id and a.status='ACCEPTED'
     and ((t.poster_id=auth.uid() and a.applicant_id=p_other_user)
       or (a.applicant_id=auth.uid() and t.poster_id=p_other_user))
 )
$$;
revoke all on function public.can_open_task_conversation(uuid,uuid) from public;
grant execute on function public.can_open_task_conversation(uuid,uuid) to authenticated;
drop policy if exists "conversation participants create" on public.conversations;
create policy "task parties create conversation" on public.conversations for insert
 with check (
   task_id is not null and public.can_open_task_conversation(task_id,
     case when participant_one=auth.uid() then participant_two else participant_one end)
   and (participant_one=auth.uid() or participant_two=auth.uid())
 );
