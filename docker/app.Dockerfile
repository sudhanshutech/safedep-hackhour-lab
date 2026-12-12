# syntax=docker/dockerfile:1
# Production image for app-node. Builds FROM the base image, so the npm install
# below is checked by pmg without any `pmg` prefix. Runs as a non-root user.
#
#   docker build -f docker/app.Dockerfile --build-arg BASE_IMAGE=hackhour-node-base:22 \
#     --secret id=safedep_api_key,env=SAFEDEP_API_KEY \
#     --secret id=safedep_tenant_id,env=SAFEDEP_TENANT_ID \
#     -t hackhour-node:local .

ARG BASE_IMAGE=hackhour-node-base:22

# ---- dependencies --------------------------------------------------------
FROM ${BASE_IMAGE} AS deps
ARG PMG_ENDPOINT_ID=docker:hackhour-node
WORKDIR /app
COPY app-node/package.json app-node/package-lock.json ./

# The SafeDep key is mounted for this step only and never stored in a layer.
# Without it, pmg still blocks; it just doesn't report the build to the cloud.
RUN --mount=type=secret,id=safedep_api_key,env=SAFEDEP_API_KEY \
    --mount=type=secret,id=safedep_tenant_id,env=SAFEDEP_TENANT_ID \
    if [ -n "${SAFEDEP_API_KEY:-}" ] && [ -n "${SAFEDEP_TENANT_ID:-}" ]; then export PMG_CLOUD_ENABLED=true; fi; \
    export PMG_CLOUD_ENDPOINT_ID="$PMG_ENDPOINT_ID"; \
    rc=0; \
    npm ci --omit=dev --no-audit --no-fund || rc=$?; \
    if [ "${PMG_CLOUD_ENABLED:-}" = "true" ]; then \
      pmg cloud sync --timeout 60s && echo "pmg: build events synced as $PMG_ENDPOINT_ID" \
        || echo "pmg: cloud sync failed (see above)"; \
    fi; \
    exit $rc

# ---- runtime -------------------------------------------------------------
# Same base, so anything that installs packages at runtime is guarded too.
FROM ${BASE_IMAGE}
ENV NODE_ENV=production PORT=3000
WORKDIR /app
COPY --from=deps --chown=node:node /app/node_modules ./node_modules
COPY --chown=node:node app-node/ ./
USER node
EXPOSE 3000
CMD ["node", "server.js"]
