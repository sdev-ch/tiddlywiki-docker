# TiddlyWiki Docker

Run a private, self-hosted notebook with Docker Compose. Link notes, tag projects and keep your wiki files in a persistent volume on your machine.

[Docker Hub](https://hub.docker.com/r/sdevch/tiddlywiki) · [Image tags](https://hub.docker.com/r/sdevch/tiddlywiki/tags) · [TiddlyWiki](https://tiddlywiki.com) · [Install Docker](https://docs.docker.com/get-docker/)

![TiddlyWiki running in Docker with linked project notes and a Docker reference](docs/tiddlywiki.png)

*Actual browser capture of the 5.4.1 container with sample notes. A new volume starts with the standard server edition.*

## Start a new wiki

Use Docker with Compose v2 and a POSIX shell. **Upgrading an existing installation?** Read [Recover an older wiki](#recover-an-older-wiki) first.

```sh
git clone https://github.com/sdev-ch/tiddlywiki-docker.git
cd tiddlywiki-docker
cp .env.example .env
chmod 600 .env
```

Set a unique password in `.env` before starting. For example, generate one with `openssl rand -hex 24`. Keep this file private. Choose **one** installation method.

| Command | Image | When to use |
| --- | --- | --- |
| `./deploy.sh local` | `tiddlywiki:latest` | Build TiddlyWiki **5.4.1** on Node.js 24 Alpine from this checkout |
| `./deploy.sh hub` or `./deploy.sh` | `sdevch/tiddlywiki:latest` | Pull the published Docker Hub image. The tag is mutable and was tested here with **5.3.5** |

Open [http://localhost:8080](http://localhost:8080) and sign in with the configured credentials. Use the same deployment command for subsequent updates. Plain `docker compose up` defaults to the Hub image unless you set `IMAGE_NAME=tiddlywiki:latest` in `.env` after building locally. Avoid downgrading an existing wiki.

## Configuration

| Setting | Default | Purpose |
| --- | --- | --- |
| `USERNAME`, `PASSWORD` | Required | Use letters, digits or `_.@-` for the login. Avoid colons, line breaks and surrounding spaces in passwords. |
| `WIKI_NAME` | `mywiki` in Compose, `wiki` in the image | Folder inside `/wiki`. Changing it selects a different notebook. |
| `VOLUME_NAME` | `tiddlywiki_data` | Named volume mounted at `/wiki` |
| `PORT`, `BIND_ADDRESS` | `8080`, `127.0.0.1` | Host port and interface. Compose keeps the container on port 8080. |
| `CONTAINER_NAME` | `tiddlywiki_instance` | Docker container name |
| `NODE_MEM` | `256` in Compose | Sets the Node old-space budget to 80% of this value in MiB |
| `PATH_PREFIX` | Empty | Optional proxy path such as `/notes` |
| `ROOT_TIDDLER`, `RENDER_TYPE`, `SERVE_TYPE` | `$:/core/save/all`, `text/plain`, `text/html` | Root document and response formats |

Keep the host binding local. Use HTTPS through a reverse proxy for remote access. HTTP Basic authentication alone does not encrypt traffic. Docker administrators can inspect container environment variables. The local build also accepts `PASSWORD_FILE` instead of `PASSWORD` with a mounted secret file when running directly with Docker. The image listens on `HOST=0.0.0.0` inside the container.

## Recover an older wiki

The old deployment script mounted `tiddlywiki_data` at `/var/lib/tiddlywiki`, while the image wrote to `/wiki`. Your notes may be in an anonymous volume. **Keep the old container and its volumes until you have checked the restored notes.**

```sh
docker inspect tiddlywiki_instance --format '{{range .Mounts}}{{println .Destination .Name .Source}}{{end}}'
docker stop tiddlywiki_instance
mkdir -m 700 old-wiki
docker cp tiddlywiki_instance:/wiki/. ./old-wiki/
find old-wiki -name tiddlywiki.info
```

Set `WIKI_NAME` to the folder containing the correct info file. Use a fresh volume and a different container name for the migration. For the default Node user, copy the backup as follows.

```sh
docker volume create tw_recovered
docker run --rm -v tw_recovered:/dest -v "$PWD/old-wiki:/src:ro" busybox \
  sh -ec 'test -z "$(ls -A /dest)" && cp -a /src/. /dest/ && chown -R 1000:1000 /dest'
```

Set `VOLUME_NAME=tw_recovered` and `CONTAINER_NAME=tw_recovered_instance` in `.env`, then run `./deploy.sh local`. Open several notes and verify attachments before retiring the original installation.

## Back up and maintain

From the checkout, stop writes during the backup. This command uses the service's configured volume and writes the archive to the host.

```sh
umask 077
docker compose stop
container=$(docker compose ps -aq tiddlywiki)
image=$(docker inspect -f '{{.Image}}' "$container")
docker run --rm --volumes-from "$container:ro" --entrypoint tar "$image" \
  -czf - -C /wiki . > tiddlywiki_backup.tar.gz
tar -tzf tiddlywiki_backup.tar.gz
docker compose start
```

Move each verified archive to a safe location before the next backup. To restore, extract it into an empty `old-wiki` directory and follow the fresh-volume steps above.

```sh
docker compose ps
docker compose logs --tail 50
docker compose down
```

The last command removes the Compose container but keeps the named volume. Avoid `down -v` unless you intend to erase data.

## Build and verify

```sh
docker build -t tiddlywiki:latest .
./smoke.sh tiddlywiki:latest
docker pull sdevch/tiddlywiki:latest
./smoke.sh sdevch/tiddlywiki:latest
```

The test uses Docker, OpenSSL and curl 7.71+ to check authentication and read a note after recreating a disposable container. Build arguments remain `NODE_IMAGE`, `USER_NAME` and `WIKI_VER`. For a corporate CA, set `NPM_CA_FILE` to a trusted PEM bundle when running `./deploy.sh local`.

### Docker Hub release

Only maintainers with push access should run these commands. Publish a versioned tag first. Update `latest` separately after verifying the pulled image.

```sh
docker login
docker tag tiddlywiki:latest sdevch/tiddlywiki:5.4.1
docker push sdevch/tiddlywiki:5.4.1
docker pull sdevch/tiddlywiki:5.4.1
./smoke.sh sdevch/tiddlywiki:5.4.1
```

To promote the verified version, run `docker tag sdevch/tiddlywiki:5.4.1 sdevch/tiddlywiki:latest` and `docker push sdevch/tiddlywiki:latest`.
