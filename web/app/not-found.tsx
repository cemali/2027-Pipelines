import { connection } from "next/server";

export default async function NotFound() {
  // The nonce in the security policy changes on every request, so this can't be prebuilt.
  await connection();
  return (
    <main>
      <h1>404</h1>
      <p>There is nothing here.</p>
    </main>
  );
}
