"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { cookies } from "next/headers";

export async function createWorkspace(formData: FormData) {
  const name = String(formData.get("name") ?? "").trim();

  if (name.length < 2 || name.length > 100) {
    redirect("/workspace/new?error=Invalid%20workspace%20name");
  }

  const supabase = await createClient();

  const { data, error } = await supabase.rpc("create_workspace", {
    workspace_name: name,
  });

  if (error || !data) {
    redirect(
      `/workspace/new?error=${encodeURIComponent(
        error?.message ?? "Could not create workspace"
      )}`
    );
  }

  redirect("/dashboard");
}

export async function selectOrganization(formData: FormData) {
  const organizationId = String(
    formData.get("organization_id") ?? ""
  ).trim();

  if (!organizationId) {
    redirect("/workspace/select?error=Please%20select%20an%20organization");
  }

  const supabase = await createClient();

  const { data: claimsData } = await supabase.auth.getClaims();
  const userId = claimsData?.claims?.sub;

  if (!userId) {
    redirect("/login");
  }

  // Verify membership before accepting the organization ID.
  const { data: membership, error } = await supabase
    .from("organization_members")
    .select("organization_id")
    .eq("organization_id", organizationId)
    .eq("user_id", userId)
    .maybeSingle();

  if (error || !membership) {
    redirect("/workspace/select?error=Invalid%20organization%20selection");
  }

  const cookieStore = await cookies();

  cookieStore.set("active_organization_id", membership.organization_id, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: 60 * 60 * 24 * 30,
  });

  redirect("/dashboard");
}
