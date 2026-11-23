#!/bin/sh
set -eu

exec /opt/llamafile/model.llamafile \
    --server \
    --nobrowser \
    --host 0.0.0.0 \
    --port "${PORT:-8080}" \
    --threads "${THREADS:-2}" \
    --ctx-size "${CONTEXT_SIZE:-2048}"
