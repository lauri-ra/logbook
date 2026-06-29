# Multi-stage build → tiny static binary on a distroless base.

FROM golang:1.26 AS build
WORKDIR /src
# go.sum is added in Phase B1 once external deps exist.
COPY go.mod ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -o /bin/server .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /bin/server /server
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/server"]
