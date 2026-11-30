const http = require("node:http");

/**
 * Create the HTTP request handler for health, root, and info routes.
 * @param {object} [options]
 * @param {string} [options.environment]
 * @param {string} [options.version]
 * @returns {(req: http.IncomingMessage, res: http.ServerResponse) => void}
 */
function createRequestHandler(options = {}) {
  const environment = options.environment || process.env.APP_ENV || "development";
  const version = options.version || process.env.APP_VERSION || "1.0.0";

  return (req, res) => {
    const urlPath = (req.url || "/").split("?")[0];

    if (req.method === "GET" && urlPath === "/health") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          status: "healthy",
          environment,
          version,
          timestamp: new Date().toISOString()
        })
      );
      return;
    }

    if (req.method === "GET" && urlPath === "/api/info") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          service: "lab7-cicd-demo",
          environment,
          version,
          nodeVersion: process.version
        })
      );
      return;
    }

    if (req.method === "GET" && urlPath === "/") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(
        JSON.stringify({
          message: "CI/CD Demo Service is running",
          endpoints: ["/", "/health", "/api/info"]
        })
      );
      return;
    }

    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ error: "Not Found", path: urlPath }));
  };
}

/**
 * Create the HTTP application server with health, root, and info routes.
 * @param {object} [options]
 * @param {string} [options.environment]
 * @param {string} [options.version]
 * @returns {http.Server}
 */
function createApp(options = {}) {
  return http.createServer(createRequestHandler(options));
}

module.exports = { createApp, createRequestHandler };
