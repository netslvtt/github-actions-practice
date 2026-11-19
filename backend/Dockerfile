FROM golang:1.22-alpine AS builder
WORKDIR /build
# Keep the dependency layer reusable when only the source changes.
COPY backend/go.mod backend/go.sum ./
RUN go mod download
COPY backend/main.go ./
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/app .

FROM gcr.io/distroless/static-debian12:nonroot
WORKDIR /app
# Package the UI so the runtime image needs no host bind mount.
COPY --from=builder /out/app /app/app
COPY frontend/ /app/static/
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/app/app"]
