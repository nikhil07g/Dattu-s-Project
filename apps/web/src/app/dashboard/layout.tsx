import Link from "next/link";
import { Suspense, type ReactNode } from "react";
import { redirect } from "next/navigation";
import { Bell, LogOut } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/supabase/config";
import { DashboardNav } from "./nav";
import { SupabaseConfigNotice } from "./ui";

export default function DashboardLayout({children}:{children:ReactNode}){
 return <Suspense fallback={<div className="grid min-h-screen place-items-center bg-[#f8fafc] text-sm text-[#667085]">Loading your workspace…</div>}><DashboardShell>{children}</DashboardShell></Suspense>;
}

async function DashboardShell({children}:{children:ReactNode}){
 if(!isSupabaseConfigured())return <div className="min-h-screen bg-[#f8fafc] px-6 py-12"><SupabaseConfigNotice/></div>;
 let user;
 try{const supabase=await createClient();const result=await supabase.auth.getUser();user=result.data.user;}catch(error){if(error instanceof Error&&error.message.includes("NEXT_REDIRECT"))throw error;}
 if(!user)redirect("/login");
 const name=(user.user_metadata?.full_name as string|undefined)||user.email?.split("@")[0]||"Builder";
 return <main className="min-h-screen bg-[#f8fafc]"><aside className="fixed inset-y-0 left-0 z-20 hidden w-60 flex-col border-r border-[#eaecf0] bg-white p-4 lg:flex"><Link href="/" className="flex items-center gap-2 px-2 py-3 text-lg font-extrabold tracking-[-.06em]"><span className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#3867f6] text-sm text-white">D</span>DELOS</Link><DashboardNav/><form action="/auth/signout" method="post" className="mt-auto"><button className="flex w-full items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium text-[#667085] hover:bg-[#f8fafc]"><LogOut size={17}/>Log out</button></form></aside><div className="lg:pl-60"><header className="sticky top-0 z-10 flex items-center justify-between border-b border-[#eaecf0] bg-white px-6 py-4"><Link href="/dashboard" className="text-sm font-medium text-[#667085]">DELOS <span className="mx-2">/</span><span className="text-[#101828]">Workspace</span></Link><div className="flex items-center gap-3"><Link href="/dashboard/notifications" className="rounded-lg p-2 text-[#667085] hover:bg-[#f2f4f7]" aria-label="Notifications"><Bell size={18}/></Link><Link href="/dashboard/profile" className="flex h-8 w-8 items-center justify-center rounded-full bg-[#e6edff] text-xs font-bold text-[#3867f6]" aria-label="My profile">{name.slice(0,1).toUpperCase()}</Link></div></header><div className="mx-auto max-w-6xl px-6 py-8">{children}</div></div></main>;
}
