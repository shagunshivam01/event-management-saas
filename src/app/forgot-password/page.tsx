import { Suspense } from "react";
import Link from "next/link";
import { requestPasswordReset } from "@/app/auth/actions";

type ForgotPasswordPageProps = {
  searchParams: Promise<{
    error?: string;
    sent?: string;
  }>;
};

export default function ForgotPasswordPage(
  props: ForgotPasswordPageProps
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
      <ForgotPasswordContent searchParams={props.searchParams} />
    </Suspense>
  );
}

async function ForgotPasswordContent({
  searchParams,
}: ForgotPasswordPageProps) {
  const { error, sent } = await searchParams;

  return (
    <main className="mx-auto flex min-h-screen max-w-md items-center px-6">
      <div className="w-full space-y-6">
        <div>
          <h1 className="text-3xl font-semibold">
            Forgot password?
          </h1>

          <p className="mt-2 text-muted-foreground">
            Enter your email and we&apos;ll send you a password
            reset link.
          </p>
        </div>

        {sent === "1" && (
          <div className="rounded-md border p-4 text-sm">
            If an account exists for that email, you&apos;ll receive
            a password reset link shortly.
          </div>
        )}

        {error && (
          <p className="text-sm text-destructive">{error}</p>
        )}

        <form action={requestPasswordReset} className="space-y-4">
          <div className="space-y-2">
            <label htmlFor="email">Email address</label>

            <input
              id="email"
              name="email"
              type="email"
              required
              autoComplete="email"
              placeholder="you@example.com"
              className="w-full rounded-md border bg-background px-3 py-2"
            />
          </div>

          <button
            type="submit"
            className="w-full rounded-md bg-primary px-4 py-2 text-primary-foreground"
          >
            Send reset link
          </button>
        </form>

        <p className="text-sm text-muted-foreground">
          Remembered your password?{" "}
          <Link href="/login" className="underline">
            Back to login
          </Link>
        </p>
      </div>
    </main>
  );
}
