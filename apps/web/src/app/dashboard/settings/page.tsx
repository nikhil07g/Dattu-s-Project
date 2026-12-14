import { Suspense } from "react";
import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/supabase/config";
import { PasswordForm } from "../forms";
import { DashboardPageFallback, PageHeading, Panel } from "../ui";

async function SettingsContent(){if(!isSupabaseConfigured())return null;const supabase=await createClient();const {data:{user}}=await supabase.auth.getUser();if(!user)return null;return <><PageHeading eyebrow="Account" title="Settings" description="Manage your sign-in details and session."/><div className="mt-6 space-y-5"><Panel className="p-5"><h2 className="text-lg font-semibold">Sign-in email</h2><p className="mt-2 text-sm text-[#667085]">{user.email}</p><p className="mt-2 text-xs text-[#98a2b3]">Email address changes are not available in this workspace yet.</p></Panel><Panel className="p-5"><h2 className="text-lg font-semibold">Change password</h2><p className="mt-1 mb-5 text-sm text-[#667085]">Use at least 8 characters for your new password.</p><PasswordForm/></Panel><Panel className="p-5"><h2 className="font-semibold">Privacy</h2><p className="mt-2 text-sm leading-6 text-[#667085]">Your account profile and activity are protected by Supabase authentication and database policies.</p></Panel></div></>}

export default function Settings(){return <Suspense fallback={<DashboardPageFallback/>}><SettingsContent/></Suspense>}
