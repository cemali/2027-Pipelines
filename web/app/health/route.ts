// The load balancer calls this. It says only that the server is up.
export function GET() {
  return Response.json({ status: "ok" });
}
