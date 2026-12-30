# The internet server, without the game: docker build -t deus-ferrum-server .
FROM rust:1.93-alpine AS build
RUN apk add --no-cache musl-dev
WORKDIR /src
COPY rust .
RUN cargo build --release --locked -p hb-server

FROM scratch
COPY --from=build /src/target/release/deus-ferrum-server /
EXPOSE 47810
USER 1000
ENTRYPOINT ["/deus-ferrum-server"]
