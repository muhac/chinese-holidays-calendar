# The holiday calendar parser. It reads ./data and writes ./docs of the directory mounted at /work:
#
#   docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" ghcr.io/muhac/chinese-holidays-calendar/parser:v1

# The published image uses the default; image.yml builds the others too
ARG GHC_VERSION=9.10

FROM haskell:${GHC_VERSION}-slim-bookworm AS build
WORKDIR /src

# Dependencies in a layer of their own: rebuilt only when parser.cabal changes
COPY parser.cabal LICENSE ./
RUN cabal update && cabal build all --enable-tests --only-dependencies

COPY parser ./parser
RUN cabal build main --enable-tests && install -D "$(cabal list-bin main --enable-tests)" /out/parser

# The final image copies from this stage, so a failing test stops the build
FROM build AS test
RUN cabal test all && cabal check

FROM debian:bookworm-slim

# GHC programs link against libgmp
RUN apt-get update \
 && apt-get install -y --no-install-recommends libgmp10 \
 && rm -rf /var/lib/apt/lists/*

# The parser uses the locale's encoding, and the data is UTF-8
ENV LANG=C.UTF-8

COPY --from=test /out/parser /usr/local/bin/parser

LABEL org.opencontainers.image.source="https://github.com/muhac/chinese-holidays-calendar" \
      org.opencontainers.image.description="Holiday calendar parser: reads ./data, writes ICS files to ./docs" \
      org.opencontainers.image.licenses="GPL-3.0-only"

WORKDIR /work
ENTRYPOINT ["parser"]
