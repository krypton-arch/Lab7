const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const { createApp, createRequestHandler } = require("../src/app");

function invokeHandler(handler, method, url) {
  let statusCode = null;
  let headers = {};
  let rawBody = "";

  const req = { method, url };
  const res = {
    writeHead(code, hdrs = {}) {
      statusCode = code;
      headers = hdrs;
    },
    end(chunk = "") {
      rawBody += chunk;
    }
  };

  handler(req, res);
  return {
    status: statusCode,
    headers,
    body: JSON.parse(rawBody)
  };
}

describe("CI/CD Demo Service", () => {
  const handler = createRequestHandler({ environment: "test", version: "1.0.0-test" });

  it("createApp returns an HTTP server instance", () => {
    const server = createApp({ environment: "test", version: "1.0.0-test" });
    assert.equal(typeof server.listen, "function");
    assert.equal(typeof server.close, "function");
  });

  it("GET / returns service banner and endpoints", () => {
    const res = invokeHandler(handler, "GET", "/");
    assert.equal(res.status, 200);
    assert.equal(res.headers["Content-Type"], "application/json");
    assert.equal(res.body.message, "CI/CD Demo Service is running");
    assert.deepEqual(res.body.endpoints, ["/", "/health", "/api/info"]);
  });

  it("GET /health returns healthy status with environment and version", () => {
    const res = invokeHandler(handler, "GET", "/health");
    assert.equal(res.status, 200);
    assert.equal(res.body.status, "healthy");
    assert.equal(res.body.environment, "test");
    assert.equal(res.body.version, "1.0.0-test");
    assert.ok(Date.parse(res.body.timestamp));
  });

  it("GET /api/info returns service metadata", () => {
    const res = invokeHandler(handler, "GET", "/api/info");
    assert.equal(res.status, 200);
    assert.equal(res.body.service, "lab7-cicd-demo");
    assert.equal(res.body.environment, "test");
    assert.equal(res.body.version, "1.0.0-test");
    assert.ok(res.body.nodeVersion.startsWith("v"));
  });

  it("GET /unknown returns 404 JSON error", () => {
    const res = invokeHandler(handler, "GET", "/unknown");
    assert.equal(res.status, 404);
    assert.equal(res.body.error, "Not Found");
    assert.equal(res.body.path, "/unknown");
  });
});
