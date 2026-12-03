import { Suspense, type ReactNode } from "react";
import Link from "next/link";
import { redirect } from "next/navigation";
import {
  Building2,
  CalendarDays,
  ChevronDown,
  LayoutDashboard,
  Plus,
  Settings2,
  Users,
} from "lucide-react";

import { createClient } from "@/lib/supabase/server";
import { getActiveOrganization } from "@/lib/organizations/active-organization";
import { selectOrganization } from "@/app/workspace/actions";

type OrganizationOption = {
  id: string;
  name: string;
  role: string;
};

export default function DashboardLayout({
  children,
}: {
  children: ReactNode;
}) {
  return (
    <Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center">
          Loading workspace...
        </div>
      }
    >
      <DashboardShell>{children}</DashboardShell>
    </Suspense>
  );
}

async function DashboardShell({ children }: { children: ReactNode }) {
  const context = await getActiveOrganization();

  if (context.status === "unauthenticated") redirect("/login");
  if (context.status === "no-organization") redirect("/workspace/new");
  if (context.status === "needs-selection") redirect("/workspace/select");

  const supabase = await createClient();

  const { data: claimsData, error: claimsError } =
    await supabase.auth.getClaims();

  const userId = claimsData?.claims?.sub;

  if (claimsError || !userId) redirect("/login");

  const { data: memberships, error: membershipError } = await supabase
    .from("organization_members")
    .select("organization_id, role")
    .eq("user_id", userId);

  if (membershipError) {
    throw new Error("Could not load your workspaces.");
  }

  const organizationIds = memberships?.map(
    (membership) => membership.organization_id,
  ) ?? [];

  const { data: organizations, error: organizationsError } =
    organizationIds.length > 0
      ? await supabase
          .from("organizations")
          .select("id, name")
          .in("id", organizationIds)
      : { data: [], error: null };

  if (organizationsError) {
    throw new Error("Could not load your workspaces.");
  }

  const workspaceOptions: OrganizationOption[] = (memberships ?? [])
    .flatMap((membership) => {
      const organization = organizations?.find(
        (item) => item.id === membership.organization_id,
      );

      if (!organization) return [];

      return [
        {
          id: organization.id,
          name: organization.name,
          role: membership.role,
        },
      ];
    });

  const activeOrganization = context.organization;

  return (
    <div className="flex min-h-screen bg-background">
      <aside className="sticky top-0 flex h-screen w-64 shrink-0 flex-col border-r bg-card">
        <div className="border-b px-5 py-5">
          <Link href="/dashboard" className="flex items-center gap-2">
            <div className="flex size-9 items-center justify-center rounded-lg bg-primary text-primary-foreground">
              <Building2 className="size-5" />
            </div>
            <span className="text-lg font-semibold tracking-tight">
              EventFlow
            </span>
          </Link>
        </div>

        <div className="border-b p-4">
          <p className="mb-2 px-1 text-xs font-medium uppercase tracking-wider text-muted-foreground">
            Workspace
          </p>

          <details className="group relative">
            <summary className="flex cursor-pointer list-none items-center justify-between rounded-lg border p-3 hover:bg-accent">
              <div className="min-w-0">
                <p className="truncate text-sm font-medium">
                  {activeOrganization.name}
                </p>
                <p className="text-xs capitalize text-muted-foreground">
                  {activeOrganization.role}
                </p>
              </div>
              <ChevronDown className="ml-2 size-4 shrink-0 text-muted-foreground transition-transform group-open:rotate-180" />
            </summary>

            <div className="absolute left-0 right-0 top-full z-50 mt-2 rounded-lg border bg-popover p-2 shadow-lg">
              <p className="px-2 py-1.5 text-xs font-medium text-muted-foreground">
                Your workspaces
              </p>

              {workspaceOptions.map((workspace) => (
                <form action={selectOrganization} key={workspace.id}>
                  <input
                    type="hidden"
                    name="organization_id"
                    value={workspace.id}
                  />
                  <button
                    type="submit"
                    disabled={workspace.id === activeOrganization.id}
                    className="flex w-full items-center justify-between rounded-md px-2 py-2 text-left text-sm hover:bg-accent disabled:cursor-default disabled:opacity-60"
                  >
                    <span className="truncate">{workspace.name}</span>
                    {workspace.id === activeOrganization.id && (
                      <span className="ml-2 text-xs text-muted-foreground">
                        Active
                      </span>
                    )}
                  </button>
                </form>
              ))}

              <div className="my-2 border-t" />

              <Link
                href="/workspace/new"
                className="flex items-center gap-2 rounded-md px-2 py-2 text-sm font-medium hover:bg-accent"
              >
                <Plus className="size-4" />
                Create workspace
              </Link>
            </div>
          </details>
        </div>

        <nav className="flex-1 space-y-1 overflow-y-auto p-3">
          <p className="px-2 pb-2 pt-1 text-xs font-medium uppercase tracking-wider text-muted-foreground">
            Workspace menu
          </p>

          <Link
            href="/dashboard"
            className="flex items-center gap-3 rounded-lg bg-accent px-3 py-2.5 text-sm font-medium text-accent-foreground"
          >
            <LayoutDashboard className="size-4" />
            Dashboard
          </Link>

          <SidebarPlaceholder icon={<Users className="size-4" />} label="Clients" />
          <SidebarPlaceholder
            icon={<CalendarDays className="size-4" />}
            label="Events"
          />
          <SidebarPlaceholder
            icon={<Users className="size-4" />}
            label="Team"
          />

          <div className="!my-4 border-t" />

          <p className="px-2 pb-2 text-xs font-medium uppercase tracking-wider text-muted-foreground">
            Preferences
          </p>

          <SidebarPlaceholder
            icon={<Settings2 className="size-4" />}
            label="Settings"
          />
        </nav>

        <div className="border-t p-4">
          <p className="truncate text-sm font-medium">
            {activeOrganization.name}
          </p>
          <p className="text-xs capitalize text-muted-foreground">
            {activeOrganization.role}
          </p>
        </div>
      </aside>

      <main className="min-w-0 flex-1">{children}</main>
    </div>
  );
}

function SidebarPlaceholder({
  icon,
  label,
}: {
  icon: ReactNode;
  label: string;
}) {
  return (
    <div
      aria-disabled="true"
      title="Coming soon"
      className="flex cursor-not-allowed items-center gap-3 rounded-lg px-3 py-2.5 text-sm text-muted-foreground opacity-60"
    >
      {icon}
      {label}
      <span className="ml-auto text-[10px]">Soon</span>
    </div>
  );
}
