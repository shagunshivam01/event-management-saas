import { Suspense } from "react";
import { redirect } from "next/navigation";
import { getActiveOrganization } from "@/lib/organizations/active-organization";
import { signOut } from "@/app/auth/actions";

export default function DashboardPage() {
  return (
    <Suspense
      fallback={
        <main className="min-h-screen p-8">
          <div className="text-sm text-muted-foreground">
            Loading your organization...
          </div>
        </main>
      }
    >
      <DashboardContent />
    </Suspense>
  );
}

async function DashboardContent() {
  const context = await getActiveOrganization();

  if (context.status === "unauthenticated") {
    redirect("/login");
  }

  if (context.status === "no-organization") {
    redirect("/workspace/new");
  }

  if (context.status === "needs-selection") {
    redirect("/workspace/select");
  }

  const { organization } = context;

  return (
    <main className="min-h-screen p-8">
      <header className="flex items-center justify-between">
        <div>
          <p className="text-sm text-muted-foreground">
            Event management workspace
          </p>
          <h1 className="text-3xl font-semibold">
            {organization.name}
          </h1>
        </div>

        <form action={signOut}>
          <button
            type="submit"
            className="rounded-md border px-4 py-2"
          >
            Sign out
          </button>
        </form>
      </header>

      <section className="mt-12 rounded-xl border p-6">
        <h2 className="text-xl font-medium">
          Welcome to your dashboard
        </h2>
        <p className="mt-2 text-muted-foreground">
          Your organization is ready.
        </p>
        <p className="mt-4 text-sm">
          Your role: <strong>{organization.role}</strong>
        </p>
      </section>
    </main>
  );
}
