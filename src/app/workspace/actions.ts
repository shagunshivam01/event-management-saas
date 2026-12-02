"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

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
