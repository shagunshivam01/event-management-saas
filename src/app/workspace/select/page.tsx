import { Suspense } from "react";
import { redirect } from "next/navigation";
import { getActiveOrganization } from "@/lib/organizations/active-organization";
import { selectOrganization } from "@/app/workspace/actions";

type PageProps = {
  searchParams: Promise<{
    error?: string;
  }>;
};

export default function SelectWorkspacePage(props: PageProps) {
  return (
    <Suspense
      fallback={
        <main className="flex min-h-screen items-center justify-center p-6">
          <p className="text-sm text-muted-foreground">
            Loading organizations...
          </p>
        </main>
      }
    >
      <SelectWorkspaceContent searchParams={props.searchParams} />
    </Suspense>
  );
}

async function SelectWorkspaceContent({ searchParams }: PageProps) {
  const { error } = await searchParams;

  const context = await getActiveOrganization();

  if (context.status === "unauthenticated") {
    redirect("/login");
  }

  if (context.status === "no-organization") {
    redirect("/workspace/new");
  }

  if (context.status === "ready") {
    redirect("/dashboard");
  }

  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <section className="w-full max-w-lg space-y-6">
        <div className="space-y-2">
          <p className="text-sm text-muted-foreground">
            Event management
          </p>
          <h1 className="text-2xl font-semibold">
            Select an organization
          </h1>
          <p className="text-sm text-muted-foreground">
            Choose the organization you want to work in.
          </p>
        </div>

        {error && (
          <p className="rounded-md border border-destructive/30 bg-destructive/5 p-3 text-sm text-destructive">
            {error}
          </p>
        )}

        <div className="space-y-3">
          {context.organizations.map((organization) => (
            <form key={organization.id} action={selectOrganization}>
              <input
                type="hidden"
                name="organization_id"
                value={organization.id}
              />

              <button
                type="submit"
                className="flex w-full items-center justify-between rounded-lg border p-4 text-left transition-colors hover:bg-accent"
              >
                <span className="space-y-1">
                  <span className="block font-medium">
                    {organization.name}
                  </span>
                  <span className="block text-sm capitalize text-muted-foreground">
                    {organization.role}
                  </span>
                </span>

                <span aria-hidden="true">→</span>
              </button>
            </form>
          ))}
        </div>
      </section>
    </main>
  );
}
