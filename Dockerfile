ARG NODE_IMAGE=node:24-alpine
FROM ${NODE_IMAGE}
ARG WIKI_VER=5.4.1
ARG USER_NAME=node
LABEL maintainer="coding@sdev.ch" \
      org.opencontainers.image.source="https://github.com/sdev-ch/tiddlywiki-docker" \
      org.opencontainers.image.url="https://tiddlywiki.com" \
      org.opencontainers.image.version="${WIKI_VER}"
ENV NODE_ENV=production WIKI_NAME=wiki PORT=8080 HOST=0.0.0.0 PATH_PREFIX=""
RUN --mount=type=secret,id=npm_ca \
    if [ -f /run/secrets/npm_ca ]; then export NODE_EXTRA_CA_CERTS=/run/secrets/npm_ca; fi && \
    npm install -g --ignore-scripts --no-audit --no-fund "tiddlywiki@${WIKI_VER}" && \
    npm cache clean --force && mkdir -p /wiki && chown "${USER_NAME}" /wiki
COPY --chmod=0555 tiddlywiki-init /usr/local/bin/tiddlywiki-init
USER ${USER_NAME}
WORKDIR /wiki
VOLUME /wiki
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s CMD node -e "require('http').get({host:process.env.HOST==='0.0.0.0'?'127.0.0.1':process.env.HOST,port:process.env.PORT,path:(process.env.PATH_PREFIX||'')+'/status'},r=>process.exit(r.statusCode===401?0:1)).on('error',()=>process.exit(1))"
ENTRYPOINT ["/usr/local/bin/tiddlywiki-init"]
