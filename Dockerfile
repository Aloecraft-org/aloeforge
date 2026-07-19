FROM gitea/gitea:1.24 AS build
RUN apk add --no-cache fuse3-dev pkgconf gcc musl-dev python3-dev linux-headers py3-pip \
 && python3 -m venv --copies /opt/aloelite \
 && /opt/aloelite/bin/pip install --no-cache-dir 'aloelite[fuse]==0.3.0rc4'

FROM gitea/gitea:1.24
RUN apk add --no-cache fuse3 python3 \
 && echo "user_allow_other" >> /etc/fuse.conf
COPY --from=build /opt/aloelite /opt/aloelite
COPY entrypoint.sh /usr/local/bin/forge-entrypoint
RUN chmod +x /usr/local/bin/forge-entrypoint

# Route Gitea's mmap-backed stores into its (mounted) sqlite DB / memory,
# and its sqlite DB to the sidecar file, via the image's env-to-ini support.
ENV GITEA__indexer__ISSUE_INDEXER_TYPE=db \
    GITEA__session__PROVIDER=db \
    GITEA__queue__TYPE=channel \
    GITEA__database__DB_TYPE=sqlite3 \
    GITEA__database__PATH=/forge/gitea.db \
    GITEA__server__SSH_PORT=2222 \
    GITEA__server__SSH_LISTEN_PORT=22

# /forge holds the two files: forge.sqlite (the aloelite volume) + gitea.db
VOLUME ["/forge"]
EXPOSE 3000 22
ENTRYPOINT ["/usr/local/bin/forge-entrypoint"]
