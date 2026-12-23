import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

export default async function HomePage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (user) redirect("/dashboard");

  return (
    <main className="min-h-screen flex items-center justify-center px-5 py-12">
      <section className="max-w-3xl text-center">
        <div className="mx-auto mb-6 inline-flex min-h-14 items-center justify-center rounded-2xl bg-[#00B86B] px-5 text-xl font-bold tracking-[0.04em] text-white">Truvexa</div>
        <p className="mb-3 text-sm font-semibold uppercase tracking-[.18em] text-[#009B59]">Business operations</p>
        <h1 className="text-4xl font-bold tracking-tight sm:text-6xl">Run your business with clarity.</h1>
        <p className="mx-auto mt-5 max-w-xl text-base leading-7 text-[#687B70]">Products, stock, customers and sales in one workspace.</p>
        <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row">
          <Link className="btn" href="/register">Create your workspace</Link>
          <Link className="btn-secondary" href="/login">Sign in</Link>
        </div>
      </section>
    </main>
  );
}
