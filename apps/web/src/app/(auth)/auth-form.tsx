"use client";
import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { z } from "zod";
import { ArrowLeft, ArrowRight, CheckCircle2 } from "lucide-react";

const schema = z.object({ fullName: z.union([z.string().min(2), z.literal("")]).optional(), phone: z.union([z.string().regex(/^\+?[0-9 ()-]{8,18}$/, "Enter a valid phone number."), z.literal("")]).optional(), email: z.string().email(), password: z.string().min(8) });
export function AuthForm({ mode }: { mode: "login" | "signup" }) {
 const router=useRouter(); const [error,setError]=useState(""); const [notice,setNotice]=useState(""); const [loading,setLoading]=useState(false);
 async function submit(form: FormData) {
  setError("");setNotice("");
  const input={fullName:String(form.get("fullName")||""),phone:String(form.get("phone")||""),email:String(form.get("email")||""),password:String(form.get("password")||"")};
  const parsed=schema.safeParse(input);if(!parsed.success){setError(parsed.error.issues[0]?.message||"Check your details and try again.");return;}if(mode==="signup"&&(!input.fullName||!input.phone)){setError("Add your name and phone number.");return;}
  if(mode==="signup"&&input.password!==String(form.get("confirmPassword")||"")){setError("Passwords do not match.");return;}
  setLoading(true);
  try { const supabase=createClient();
   if(mode==="signup") {const {data,error}=await supabase.auth.signUp({email:input.email,password:input.password,options:{data:{full_name:input.fullName,phone:input.phone},emailRedirectTo:`${location.origin}/auth/callback`}});if(error)throw error;if(data.session){router.push("/dashboard");router.refresh();}else setNotice("Check your email to confirm your account, then come back to log in.");}
   else {const {error}=await supabase.auth.signInWithPassword({email:input.email,password:input.password});if(error)throw error;router.push("/dashboard");router.refresh();}
  } catch(e){setError(e instanceof Error?e.message:"Something went wrong. Please try again.");}finally{setLoading(false);}
 }
 async function reset(form: FormData){const email=String(form.get("email")||"");const parsed=z.string().email().safeParse(email);if(!parsed.success){setError("Enter your email first.");return;}try{const supabase=createClient();const {error}=await supabase.auth.resetPasswordForEmail(email,{redirectTo:`${location.origin}/auth/callback`});if(error)throw error;setNotice("If an account exists for this email, a reset link is on its way.");}catch(e){setError(e instanceof Error?e.message:"Could not send reset email.");}}
 return <div className="w-full max-w-[420px]">
  <Link href="/" className="mb-12 inline-flex items-center gap-2 text-sm font-medium text-[#667085] hover:text-[#101828]"><ArrowLeft size={16}/> Back to Delos</Link>
  <Link href="/" className="flex items-center gap-2 text-lg font-extrabold tracking-[-.06em]"><span className="flex h-8 w-8 items-center justify-center rounded-xl bg-[#3867f6] text-sm text-white">D</span>DELOS</Link>
  <h1 className="mt-10 text-3xl font-semibold tracking-[-.045em]">{mode==="signup"?"Start building here.":"Welcome back."}</h1><p className="mt-2 text-sm text-[#667085]">{mode==="signup"?"Create your account and find your next opportunity.":"Log in to pick up where you left off."}</p>
  <form action={submit} className="mt-8 space-y-4">{mode==="signup"&&<><label className="block text-sm font-medium">Full name<input name="fullName" autoComplete="name" required minLength={2} placeholder="Your name" className="auth-input mt-2"/></label><label className="block text-sm font-medium">Phone number<input name="phone" type="tel" autoComplete="tel" required placeholder="+91 98765 43210" className="auth-input mt-2"/></label></>}<label className="block text-sm font-medium">Email address<input name="email" type="email" autoComplete="email" required placeholder="you@example.com" className="auth-input mt-2"/></label><label className="block text-sm font-medium">Password<input name="password" type="password" autoComplete={mode==="signup"?"new-password":"current-password"} required minLength={8} placeholder="At least 8 characters" className="auth-input mt-2"/></label>{mode==="signup"&&<label className="block text-sm font-medium">Confirm password<input name="confirmPassword" type="password" autoComplete="new-password" required minLength={8} placeholder="Enter password again" className="auth-input mt-2"/></label>}
  {error&&<p role="alert" className="rounded-lg bg-[#fef3f2] px-3 py-2.5 text-sm text-[#b42318]">{error}</p>}{notice&&<p role="status" className="rounded-lg bg-[#ecfdf3] px-3 py-2.5 text-sm text-[#027a48]"><CheckCircle2 className="mr-1 inline" size={15}/>{notice}</p>}
  <button disabled={loading} className="w-full rounded-lg bg-[#3867f6] px-4 py-3 text-sm font-semibold text-white transition hover:bg-blue-700 disabled:opacity-60">{loading?"Please wait…":mode==="signup"?"Create account":"Log in"}<ArrowRight className="ml-2 inline" size={16}/></button></form>
  {mode==="login"&&<form action={reset} className="mt-4 text-center"><input type="hidden" name="email" value=""/><button type="button" onClick={()=>{const email=document.querySelector<HTMLInputElement>('input[name="email"]')?.value||"";const parsed=z.string().email().safeParse(email);if(!parsed.success){setError("Enter your email first.");return;}void (async()=>{try{const {error}=await createClient().auth.resetPasswordForEmail(email,{redirectTo:`${location.origin}/auth/callback`});if(error)throw error;setNotice("If an account exists for this email, a reset link is on its way.");}catch(e){setError(e instanceof Error?e.message:"Could not send reset email.");}})()}} className="text-xs font-medium text-[#3867f6] hover:underline">Forgot password?</button></form>}
  <p className="mt-7 text-center text-sm text-[#667085]">{mode==="signup"?"Already have an account?":"New to Delos?"} <Link className="font-semibold text-[#3867f6] hover:underline" href={mode==="signup"?"/login":"/signup"}>{mode==="signup"?"Log in":"Create an account"}</Link></p>
  {mode==="signup"&&<p className="mt-8 text-center text-xs leading-5 text-[#98a2b3]">By joining, you agree to our <Link href="/terms" className="underline">Terms</Link> and <Link href="/privacy" className="underline">Privacy Policy</Link>.</p>}
 </div>
}
