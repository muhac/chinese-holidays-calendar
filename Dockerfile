# The holiday calendar parser as an image, so that generating a calendar does not mean installing GHC and
# building the parser and everything it depends on from Hackage every time.
#
#   docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" ghcr.io/muhac/chinese-holidays-calendar/parser:v1
#
# It reads ./data and writes ./docs of the directory mounted at /work, and takes the CALENDAR_* variables.

# The published image is built with this one; the workflow also builds with the others the parser supports
ARG GHC_VERSION=9.10

FROM haskell:${GHC_VERSION}-slim-bookworm AS build
WORKDIR /src

# The dependencies first, the tests' too: they change far less often than the parser, and this layer is kept
# until they do
COPY parser.cabal LICENSE ./
RUN cabal update && cabal build all --enable-tests --only-dependencies

COPY parser ./parser
RUN cabal build main --enable-tests && install -D "$(cabal list-bin main --enable-tests)" /out/parser

# The image takes the parser from this stage, so one that fails its tests is never built, let alone published
FROM build AS test
RUN cabal test all && cabal check

FROM debian:bookworm-slim

# What a GHC program links against at run time
RUN apt-get update \
 && apt-get install -y --no-install-recommends libgmp10 \
 && rm -rf /var/lib/apt/lists/*

# The parser reads and writes text in the locale's encoding, and the data is UTF-8
ENV LANG=C.UTF-8

COPY --from=test /out/parser /usr/local/bin/parser

LABEL org.opencontainers.image.source="https://github.com/muhac/chinese-holidays-calendar" \
      org.opencontainers.image.description="Holiday calendar parser: reads ./data, writes ICS files to ./docs" \
      org.opencontainers.image.licenses="GPL-3.0-only"

WORKDIR /work
ENTRYPOINT ["parser"]
