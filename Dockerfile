# syntax=docker/dockerfile:1

# Base images are pinned by digest, so that builds are reproducible.

# Build the front end.
FROM node:26.15.0-trixie-slim@sha256:d1bc497dd8ceb2b022365a924f667bca16d1cfe64079911ede70f426a8346818 AS web
WORKDIR /src/web
COPY web/package.json web/pnpm-lock.yaml web/pnpm-workspace.yaml web/.npmrc ./
# Install the pnpm version from the packageManager field in package.json.
RUN npm install --global "$(node --print "require('./package.json').packageManager")"
RUN pnpm install --frozen-lockfile
COPY web/ ./
RUN pnpm build

# Build the server, with the front end embedded.
FROM golang:1.27.4-trixie@sha256:0265811751813d84b20ece57dc7af6c2f9832595c5e8dc3d138f05aca9f9bf28 AS server
WORKDIR /src
COPY go.* ./
RUN go mod download
COPY cmd/ cmd/
COPY internal/ internal/
COPY web/web.go web/
COPY --from=web /src/web/build web/build
# A static binary, so that it runs on an image without a C library.
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /diary ./cmd/diary

# The final image contains only the binary: no shell or package manager. The
# nonroot variant runs as an unprivileged user.
FROM gcr.io/distroless/static-debian13:nonroot@sha256:25ac8f0c3b2334a9eb05452266bd4697864a8c8ef0ef71e5e6480d7f92868329
COPY --from=server /diary /diary
EXPOSE 8080
ENTRYPOINT ["/diary"]
