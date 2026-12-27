import { afterEach, expect, test, vi } from "vitest";
import { GET as health } from "../app/health/route";
import { GET as version } from "../app/version/route";
import { failureIsSimulated } from "../lib/release";

afterEach(() => vi.unstubAllEnvs());

test("the version endpoint follows the environment at run time", async () => {
  vi.stubEnv("APP_VERSION", "1.2.3-abc1234");
  vi.stubEnv("APP_COLOR", "green");
  vi.stubEnv("APP_ENVIRONMENT", "test");
  expect(await version().json()).toEqual({
    version: "1.2.3-abc1234",
    color: "green",
    environment: "test",
  });

  // The same code must report something else in another environment.
  vi.stubEnv("APP_ENVIRONMENT", "prod");
  expect((await version().json()).environment).toBe("prod");
});

test("a simulated failure leaves the health check passing", () => {
  vi.stubEnv("SIMULATE_FAILURE", "true");
  expect(failureIsSimulated()).toBe(true);
  expect(health().status).toBe(200);
});

test("nothing is broken by default", () => {
  expect(failureIsSimulated()).toBe(false);
});
