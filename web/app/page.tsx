import { connection } from "next/server";
import { currentRelease, failureIsSimulated } from "../lib/release";

export default async function Home() {
  // Render on every request instead of once at build time.
  await connection();

  if (failureIsSimulated()) {
    throw new Error("Simulated failure");
  }

  const { version, color, environment } = currentRelease();
  return (
    <main data-color={color}>
      {/* The page reloads itself, so you can watch the color change during a release. */}
      <meta httpEquiv="refresh" content="2" />
      <h1>{color}</h1>
      <p>
        Version {version} in {environment}
      </p>
    </main>
  );
}
