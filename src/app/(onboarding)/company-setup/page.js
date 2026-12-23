import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { CompanySetupForm } from "@/features/companies/components/company-setup-form";

export default async function CompanySetupPage({ searchParams }) {
  const { invite } = await searchParams;
  if (typeof invite === "string" && invite) {
    redirect(`/join?invite=${encodeURIComponent(invite)}`);
  }

  const supabase = await createClient();
  const { data: { user }, error: userError } = await supabase.auth.getUser();
  if (userError || !user) redirect("/login");

  const { data: membership, error: membershipError } = await supabase
    .from("company_members")
    .select("id")
    .eq("user_id", user.id)
    .eq("status", "active")
    .maybeSingle();

  if (membershipError) throw new Error(`Unable to verify company setup: ${membershipError.message}`);
  if (membership) redirect("/dashboard");

  return (
    <main className="min-h-screen px-4 py-10">
      <div className="mx-auto max-w-3xl">
        <div className="mb-8">
          <div className="flex items-center gap-3 font-bold"><span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#00B86B] text-lg text-white">T</span> Truvexa</div>
          <h1 className="mt-8 text-3xl font-bold">Set up your company</h1>
          <p className="mt-2 text-[#687B70]">Enter your company details.</p>
        </div>
        <CompanySetupForm />
      </div>
    </main>
  );
}
