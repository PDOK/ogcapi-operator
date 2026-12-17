# Build the manager binary
FROM golang:1.27-bookworm AS builder
ARG TARGETOS
ARG TARGETARCH

WORKDIR /workspace

RUN set -eux && \
    apt-get update && \
    apt-get install --no-install-recommends -y libproj-dev pkg-config && \
# Copy the Go Modules manifests
COPY go.mod go.mod
COPY go.sum go.sum
# Include the local replacement for Traefik's unpublished dynamic/ext module before downloading dependencies.
COPY third_party/ third_party/

# cache deps before building and copying source so that we don't need to re-download as much
# and so that source changes don't invalidate our downloaded layer
RUN go mod download

# Copy the go source
COPY cmd/main.go cmd/main.go
COPY api/ api/
COPY internal/ internal/

# Build
# the GOARCH has not a default value to allow the binary be built according to the host where the command
# was called. For example, if we call make docker-build in a local env which has the Apple Silicon M1 SO
# the docker BUILDPLATFORM arg will be linux/arm64 when for Apple x86 it will be linux/amd64. Therefore,
# by leaving it empty we can ensure that the container and binary shipped on it will have the same platform.
RUN CGO_ENABLED=1 GOOS=${TARGETOS:-linux} GOARCH=${TARGETARCH:-amd64} go build -a -o manager cmd/main.go

# Use a debian base image since the manager binary is dynamically linked against PROJ (cgo)
FROM debian:bookworm-slim
RUN set -eux && \
    apt-get update && \
    apt-get install --no-install-recommends -y libproj25 proj-data ca-certificates && \
    rm -rf /var/lib/apt/lists/*
WORKDIR /
COPY --from=builder /workspace/manager .
USER 65532:65532

ENTRYPOINT ["/manager"]
