import { Suspense } from "react";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { createWorkspace } from "@/app/workspace/actions";

export default function NewWorkspacePage() {
  return (
    <Suspense
      fallback={
        <main className="mx-auto flex min-h-screen max-w-lg items-center px-6">
          <p className="text-sm text-muted-foreground">Loading...</p>
        </main>
      }
    >
      <NewWorkspaceContent />
    </Suspense>
  );
}

async function NewWorkspaceContent() {
  const supabase = await createClient();
  const { data: claimsData } = await supabase.auth.getClaims();

  if (!claimsData?.claims) {
    redirect("/login");
  }

  return (
    <main className="mx-auto flex min-h-screen max-w-lg items-center px-6">
      <div className="w-full space-y-6">
        <div>
          <h1 className="text-3xl font-semibold">
            Create your workspace
          </h1>
          <p className="mt-2 text-muted-foreground">
            Set up a workspace for your event planning business or team.
          </p>
        </div>

        <form action={createWorkspace} className="space-y-4">
          <div className="space-y-2">
            <label htmlFor="name">Workspace name</label>
            <input
              id="name"
              name="name"
              placeholder="e.g. Acme Events"
              minLength={2}
              maxLength={100}
              required
              className="w-full rounded-md border bg-background px-3 py-2"
            />
          </div>

          <button
            type="submit"
            className="w-full rounded-md bg-primary px-4 py-2 text-primary-foreground"
          >
            Create workspace
          </button>
        </form>
      </div>
    </main>
  );
}
