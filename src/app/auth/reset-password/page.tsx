import { Suspense } from "react";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { updatePassword } from "./actions";

type ResetPasswordPageProps = {
  searchParams: Promise<{ error?: string }>;
};

export default function ResetPasswordPage(
  props: ResetPasswordPageProps
) {
  return (
    <Suspense
      fallback={
        <main className="mx-auto flex min-h-screen max-w-md items-center px-6">
          <p className="text-sm text-muted-foreground">
            Loading...
          </p>
        </main>
      }
    >
      <ResetPasswordContent searchParams={props.searchParams} />
    </Suspense>
  );
}

async function ResetPasswordContent({
  searchParams,
}: ResetPasswordPageProps) {
  const { error } = await searchParams;

  const supabase = await createClient();
  const { data: claimsData } = await supabase.auth.getClaims();

  if (!claimsData?.claims) {
    redirect(
      "/login?error=Please%20open%20the%20reset%20link%20from%20your%20email"
    );
  }

  return (
    <main className="mx-auto flex min-h-screen max-w-md items-center px-6">
      <div className="w-full space-y-6">
        <div>
          <h1 className="text-3xl font-semibold">
            Set a new password
          </h1>

          <p className="mt-2 text-muted-foreground">
            Choose a strong password for your account.
          </p>
        </div>

        {error && (
          <p className="text-sm text-destructive">{error}</p>
        )}

        <form action={updatePassword} className="space-y-4">
          <div className="space-y-2">
            <label htmlFor="password">New password</label>

            <input
              id="password"
              name="password"
              type="password"
              minLength={8}
              required
              autoComplete="new-password"
              className="w-full rounded-md border bg-background px-3 py-2"
            />
          </div>

          <div className="space-y-2">
            <label htmlFor="confirmPassword">
              Confirm new password
            </label>

            <input
              id="confirmPassword"
              name="confirmPassword"
              type="password"
              minLength={8}
              required
              autoComplete="new-password"
              className="w-full rounded-md border bg-background px-3 py-2"
            />
          </div>

          <button
            type="submit"
            className="w-full rounded-md bg-primary px-4 py-2 text-primary-foreground"
          >
            Update password
          </button>
        </form>

        <p className="text-sm text-muted-foreground">
          <Link href="/login" className="underline">
            Back to login
          </Link>
        </p>
      </div>
    </main>
  );
}
