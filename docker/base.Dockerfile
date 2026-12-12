# syntax=docker/dockerfile:1
# Company base image: Node 22 with pmg built in. A platform team builds this once
# and every service builds FROM it. Every `npm install` / `pip install` in a child
# image, at build time and at runtime, goes through pmg with no change to the
# service's Dockerfile.
#
#   docker build -f docker/base.Dockerfile -t hackhour-node-base:22 .

ARG PMG_VERSION=v0.38.0
ARG NODE_IMAGE=node:22-bookworm-slim

FROM ghcr.io/safedep/pmg:${PMG_VERSION} AS pmg

FROM ${NODE_IMAGE}

# Slim images ship without CA certificates. pmg verifies registry TLS with the
# system store, so they are required (without them npm reports "socket hang up").
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# System install: shims for npm, pip, yarn, pnpm and the rest in /usr/local/lib/pmg/bin
# for every user. The binary must be root-owned in a system path.
COPY --from=pmg /opt/safedep/pmg/bin/pmg /usr/local/bin/pmg
RUN pmg setup install --system && pmg version

# RUN steps and containers don't read /etc/profile.d, so the shims lead PATH here.
# A child image that sets PATH again must keep this directory first.
ENV PATH="/usr/local/lib/pmg/bin:${PATH}"

LABEL org.opencontainers.image.title="hackhour-node-base" \
      org.opencontainers.image.description="Node 22 base image with SafeDep pmg"
