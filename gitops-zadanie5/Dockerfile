FROM debian:trixie-slim AS fetch
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ARG LLAMAFILE_URL
ARG LLAMAFILE_SHA256
# Use versions maintained in the Debian trixie repositories.
# hadolint ignore=DL3008
RUN apt-get update \
    && apt-get install --no-install-recommends -y ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*
RUN test -n "$LLAMAFILE_URL" \
    && test -n "$LLAMAFILE_SHA256" \
    && curl --fail --location --silent --show-error "$LLAMAFILE_URL" -o /tmp/model.llamafile \
    && echo "$LLAMAFILE_SHA256  /tmp/model.llamafile" | sha256sum --check \
    && chmod 0755 /tmp/model.llamafile

FROM debian:trixie-slim AS runtime
RUN groupadd --system --gid 10001 llamafile \
    && useradd --system --uid 10001 --gid 10001 --no-create-home --shell /usr/sbin/nologin llamafile \
    && mkdir -p /opt/llamafile \
    && chown llamafile:llamafile /opt/llamafile
COPY --from=fetch --chown=llamafile:llamafile /tmp/model.llamafile /opt/llamafile/model.llamafile
COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh
USER llamafile
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
