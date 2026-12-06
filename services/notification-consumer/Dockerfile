FROM golang:1.22 AS build
WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /out/notification-consumer ./cmd/notification-consumer

FROM gcr.io/distroless/static-debian12
WORKDIR /app
COPY --from=build /out/notification-consumer /app/notification-consumer
COPY config /app/config
COPY templates /app/templates
USER nonroot
ENTRYPOINT ["/app/notification-consumer"]
