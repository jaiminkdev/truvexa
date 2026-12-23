"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { companySchema } from "@/lib/validation/company";

const initial = {
  name: "", legal_name: "", email: "", phone: "", gstin: "",
  address_line_1: "", address_line_2: "", city: "", state: "", pincode: ""
};

export function CompanySetupForm() {
  const router = useRouter();
  const [form, setForm] = useState(initial);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  function update(key, value) {
    setForm(current => ({ ...current, [key]: value }));
  }

  async function submit(event) {
    event.preventDefault();
    setLoading(true);
    setError("");

    const parsed = companySchema.safeParse(form);
    if (!parsed.success) {
      setError(parsed.error.issues[0]?.message || "Please check the company details.");
      setLoading(false);
      return;
    }

    const supabase = createClient();
    const { data, error } = await supabase.rpc("create_company_workspace", {
      p_name: form.name.trim(),
      p_legal_name: form.legal_name.trim() || null,
      p_email: form.email.trim() || null,
      p_phone: form.phone.trim() || null,
      p_gstin: form.gstin.trim().toUpperCase() || null,
      p_address_line_1: form.address_line_1.trim() || null,
      p_address_line_2: form.address_line_2.trim() || null,
      p_city: form.city.trim() || null,
      p_state: form.state.trim() || null,
      p_pincode: form.pincode.trim() || null
    });

    if (error) {
      setError(error.message);
      setLoading(false);
      return;
    }

    if (!data) {
      setError("Company setup did not return a workspace. Please try again.");
      setLoading(false);
      return;
    }

    router.replace("/dashboard");
    router.refresh();
  }

  const fields = [
    ["name", "Company / trading name", true],
    ["legal_name", "Legal business name", false],
    ["email", "Business email", false],
    ["phone", "Business phone", false],
    ["gstin", "GSTIN", false],
    ["address_line_1", "Address line 1", false],
    ["address_line_2", "Address line 2", false],
    ["city", "City", false],
    ["state", "State", false],
    ["pincode", "PIN code", false]
  ];

  return (
    <form onSubmit={submit} className="card p-6 sm:p-8">
      <div className="grid gap-5 sm:grid-cols-2">
        {fields.map(([key, label, required]) => (
          <label key={key} className={`block text-sm font-medium ${key.startsWith("address") ? "sm:col-span-2" : ""}`}>
            {label}{required && <span className="text-[#DC2626]"> *</span>}
            <input
              className="field mt-2"
              required={required}
              type={key === "email" ? "email" : "text"}
              maxLength={key === "gstin" ? 15 : 180}
              value={form[key]}
              onChange={event => update(key, event.target.value)}
              placeholder={key === "gstin" ? "15-character GSTIN" : ""}
            />
          </label>
        ))}
      </div>
      <p className="mt-5 text-xs leading-5 text-[#687B70]">Currency: INR. Default tax: Indian GST.</p>
      {error && <p role="alert" className="notice-error mt-5 p-3 text-sm">{error}</p>}
      <div className="mt-7 flex justify-end">
        <button className="btn" disabled={loading}>{loading ? "Creating workspace..." : "Create company workspace"}</button>
      </div>
    </form>
  );
}
