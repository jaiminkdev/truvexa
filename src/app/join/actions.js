"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { requireUser } from "@/lib/auth/session";

const tokenSchema = z.string().regex(/^[0-9a-fA-F]{64}$/);

export async function acceptCompanyInvitation(token) {
  const parsed = tokenSchema.safeParse(token);
  if (!parsed.success) return { status: "error", message: "Invalid invitation link." };

  try {
    const { supabase } = await requireUser();
    const { error } = await supabase.rpc("accept_company_invitation", { p_token: parsed.data });

    if (error) {
      const text = error.message.toLowerCase();
      const message = text.includes("email address this invitation")
        ? "Use the invited email address."
        : text.includes("confirm your email")
          ? "Confirm your email, then retry."
          : text.includes("expired")
            ? "Invitation expired. Request a new link."
            : text.includes("already belongs")
              ? "This account already belongs to a company."
              : "Invitation invalid, expired or used.";
      return { status: "error", message };
    }

    revalidatePath("/dashboard");
    revalidatePath("/settings");
    return { status: "success" };
  } catch {
    return { status: "error", message: "Unable to accept invite. Sign in and retry." };
  }
}
