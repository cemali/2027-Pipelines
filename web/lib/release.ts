export type Release = {
  version: string;
  color: string;
  environment: string;
};

// Read these when a request arrives, never through NEXT_PUBLIC_ variables. Next.js
// bakes those into the build, and one image could then no longer serve every environment.
export function currentRelease(): Release {
  return {
    version: process.env.APP_VERSION ?? "dev",
    color: process.env.APP_COLOR ?? "local",
    environment: process.env.APP_ENVIRONMENT ?? "local",
  };
}

// A release can start and pass its health check yet still be broken for users.
// This switch reproduces that, so you can watch the pipeline catch it.
export function failureIsSimulated(): boolean {
  return process.env.SIMULATE_FAILURE === "true";
}
