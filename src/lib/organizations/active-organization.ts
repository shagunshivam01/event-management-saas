import { cookies } from "next/headers";
import { createClient } from "@/lib/supabase/server";

const ACTIVE_ORGANIZATION_COOKIE = "active_organization_id";

export type OrganizationOption = {
  id: string;
  name: string;
  role: string;
};

export type OrganizationContext =
  | { status: "unauthenticated" }
  | { status: "no-organization" }
  | { status: "needs-selection"; organizations: OrganizationOption[] }
  | { status: "ready"; organization: OrganizationOption };

export async function getActiveOrganization(): Promise<OrganizationContext> {
  const supabase = await createClient();

  const { data: claimsData, error: claimsError } =
    await supabase.auth.getClaims();

  const userId = claimsData?.claims?.sub;

  if (claimsError || !userId) {
    return { status: "unauthenticated" };
  }

  const { data: memberships, error: membershipError } = await supabase
    .from("organization_members")
    .select("organization_id, role")
    .eq("user_id", userId);

  if (membershipError) {
    throw new Error("Could not load organization memberships.");
  }

  if (!memberships?.length) {
    return { status: "no-organization" };
  }

  const organizationIds = memberships.map(
    (membership) => membership.organization_id
  );

  const { data: organizations, error: organizationsError } = await supabase
    .from("organizations")
    .select("id, name")
    .in("id", organizationIds);

  if (organizationsError) {
    throw new Error("Could not load organizations.");
  }

  const options: OrganizationOption[] = memberships.flatMap((membership) => {
    const organization = organizations?.find(
      (item) => item.id === membership.organization_id
    );

    if (!organization) {
      return [];
    }

    return [
      {
        id: organization.id,
        name: organization.name,
        role: membership.role,
      },
    ];
  });

  if (!options.length) {
    return { status: "no-organization" };
  }

  const cookieStore = await cookies();
  const selectedId = cookieStore.get(ACTIVE_ORGANIZATION_COOKIE)?.value;

  // A cookie is only accepted if it matches a current membership.
  const selectedOrganization = options.find(
    (organization) => organization.id === selectedId
  );

  if (selectedOrganization) {
    return {
      status: "ready",
      organization: selectedOrganization,
    };
  }

  // Automatically use the only available organization.
  if (options.length === 1) {
    return {
      status: "ready",
      organization: options[0],
    };
  }

  return {
    status: "needs-selection",
    organizations: options,
  };
}
