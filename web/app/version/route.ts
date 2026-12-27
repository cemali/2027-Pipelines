import { currentRelease } from "../../lib/release";

export const dynamic = "force-dynamic";

// The pipeline compares this with the version it just deployed.
export function GET() {
  return Response.json(currentRelease());
}
