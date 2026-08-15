# ---- build stage ----
FROM node:20-alpine AS builder

WORKDIR /app

# Copy manifests first so this layer caches unless dependencies change
COPY package.json yarn.lock ./

# --frozen-lockfile fails the build if yarn.lock is out of sync with
# package.json, instead of silently resolving different versions.
RUN yarn install --frozen-lockfile

COPY . .

# NOTE: Vite inlines VITE_* variables into the JS bundle at build time.
# This key IS visible in the shipped bundle. Using a build-arg keeps it out
# of git and out of the image layers of the final stage, but it does not
# make it secret from anyone who opens browser devtools.
ARG TMDB_V3_API_KEY
ENV VITE_APP_TMDB_V3_API_KEY=${TMDB_V3_API_KEY}
ENV VITE_APP_API_ENDPOINT_URL="https://api.themoviedb.org/3"

RUN yarn build

# ---- runtime stage ----
FROM nginx:stable-alpine

RUN rm -rf /usr/share/nginx/html/*
COPY --from=builder /app/dist /usr/share/nginx/html

# SPA routing + /healthz endpoint for load balancer health checks
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
