import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { signOut } from "@/app/auth/actions";

export default async function DashboardPage() {
  const supabase = await createClient();

  const { data: claimsData } = await supabase.auth.getClaims();
  const userId = claimsData?.claims?.sub;

  if (!userId) {
    redirect("/login");
  }

  const { data: membership } = await supabase
    .from("organization_members")
    .select("organization_id, role")
    .eq("user_id", userId)
    .limit(1)
    .maybeSingle();

  if (!membership) {
    redirect("/workspace/new");
  }

  const { data: organization } = await supabase
    .from("organizations")
    .select("name")
    .eq("id", membership.organization_id)
    .single();

  return (
    <main className="min-h-screen p-8">
      <header className="flex items-center justify-between">
        <div>
          <p className="text-sm text-muted-foreground">
            Event management workspace
          </p>
          <h1 className="text-3xl font-semibold">
            {organization?.name ?? "Your workspace"}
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
        <h2 className="text-xl font-medium">Welcome to your dashboard</h2>
        <p className="mt-2 text-muted-foreground">
          Your workspace is ready. Event creation will be the next milestone.
        </p>
        <p className="mt-4 text-sm">
          Your role: <strong>{membership.role}</strong>
        </p>
      </section>
    </main>
  );
}
