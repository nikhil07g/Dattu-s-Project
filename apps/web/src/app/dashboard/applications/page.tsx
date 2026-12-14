import { Suspense } from "react";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/supabase/config";
import { openConversationAction, withdrawApplicationAction } from "../actions";
import { DashboardPageFallback, EmptyState, PageHeading, Panel, StatusBadge } from "../ui";

export default function MyApplications(){return <Suspense fallback={<DashboardPageFallback/>}><MyApplicationsContent/></Suspense>}
async function MyApplicationsContent(){
 if(!isSupabaseConfigured())return null;
 const supabase=await createClient();const {data:{user}}=await supabase.auth.getUser();if(!user)return null;
 const {data:applications,error}=await supabase.from("applications").select("id,task_id,proposal,proposed_price_inr,delivery_days,status,created_at").eq("applicant_id",user.id).order("created_at",{ascending:false}).limit(50);
 const ids=(applications||[]).map(a=>a.task_id);const {data:tasks}=ids.length?await supabase.from("tasks").select("id,title,category,poster_id").in("id",ids):{data:[] as {id:string;title:string;category:string;poster_id:string}[]};const taskMap=new Map((tasks||[]).map(t=>[t.id,t]));
 return <><PageHeading eyebrow="Workspace" title="My applications" description="Track proposals you’ve sent and follow up when you’re hired."/><div className="mt-6 space-y-3">{error?<Panel className="p-5 text-sm text-rose-700">Couldn’t load applications: {error.message}</Panel>:applications?.length?applications.map(a=>{const task=taskMap.get(a.task_id);return <Panel key={a.id} className="p-5"><div className="flex flex-wrap items-start justify-between gap-3"><div><div className="text-xs text-[#667085]">{task?.category||"Task"} · Applied {new Date(a.created_at).toLocaleDateString("en-IN")}</div><h2 className="mt-1 font-semibold">{task?.title||`Task ${a.task_id.slice(0,8)}`}</h2></div><StatusBadge status={a.status}/></div><p className="mt-3 line-clamp-3 whitespace-pre-wrap text-sm text-[#475467]">{a.proposal}</p><div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-[#f2f4f7] pt-3 text-xs text-[#667085]"><span>Proposal ₹{Number(a.proposed_price_inr).toLocaleString("en-IN")} · {a.delivery_days} day delivery</span>{a.status==="PENDING"&&<form action={withdrawApplicationAction}><input type="hidden" name="applicationId" value={a.id}/><button className="font-semibold text-rose-700">Withdraw</button></form>}{a.status==="ACCEPTED"&&task?.poster_id&&<form action={openConversationAction}><input type="hidden" name="taskId" value={a.task_id}/><input type="hidden" name="otherUserId" value={task.poster_id}/><button className="font-semibold text-[#3867f6]">Message the poster</button></form>}</div></Panel>}):<EmptyState title="No applications yet" description="Apply to a task that fits your skills and your proposal will show up here." action={<Link href="/marketplace" className="font-semibold text-[#3867f6]">Browse open tasks →</Link>}/>}</div></>;
}


