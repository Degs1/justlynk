# Multi-stage build for JustLynk Go single-binary backend
FROM golang:1.26.12-alpine AS builder

WORKDIR /src
RUN apk add --no-cache ca-certificates git

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o /out/justlynk-server ./cmd/server

FROM alpine:3.21

RUN apk add --no-cache ca-certificates tzdata && \
    adduser -D -u 10001 justlynk

WORKDIR /app
COPY --from=builder /out/justlynk-server /app/justlynk-server
USER justlynk

EXPOSE 8080 1883 8883
ENTRYPOINT ["/app/justlynk-server"]
