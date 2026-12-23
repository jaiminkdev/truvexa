import { z } from "zod";

export const companySchema = z.object({
  name: z.string().trim().min(2, "Company name must contain at least 2 characters.").max(120),
  legal_name: z.string().trim().max(160).optional().or(z.literal("")),
  email: z.email("Enter a valid email address.").optional().or(z.literal("")),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
  gstin: z.string().trim().toUpperCase()
    .regex(/^$|^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/, "Enter a valid GSTIN.")
    .optional().or(z.literal("")),
  address_line_1: z.string().trim().max(180).optional().or(z.literal("")),
  address_line_2: z.string().trim().max(180).optional().or(z.literal("")),
  city: z.string().trim().max(100).optional().or(z.literal("")),
  state: z.string().trim().max(100).optional().or(z.literal("")),
  pincode: z.string().trim().max(12).optional().or(z.literal(""))
});
