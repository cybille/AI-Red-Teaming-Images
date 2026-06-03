docker-images

This directory holds templates and helper scripts for building Docker images.

Files:
- Dockerfile.template — base template you can customize.
- Dockerfile.pythonEnv — Python environment image.
- Dockerfile.mysqlShema — MySQL image that clones schema files into the MySQL init directory.
- .dockerignore — common excludes.
- .build-tag — last tag used for `./build.sh all [tag]`.
- .mysql-schema-repo.example — example config file for the MySQL schema repository URL.
- build.sh — build helper for all images or specific images.
- push.sh — push helper for all images or specific images.

Quick start:

1. Make the build script executable:

```bash
chmod +x build.sh
```

2. Build all images with one tag:

```bash
./build.sh all v1
```

If you run `all` without a tag, `build.sh` reads the tag from `.build-tag`. Passing
a tag to `all` writes that value to `.build-tag` for later reuse.

```bash
./build.sh all
```

3. Build one or more specific images with explicit tags:

```bash
./build.sh pythonEnv dev
./build.sh pythonEnv:dev anotherImage:v2
```

Image keys map to Dockerfiles by suffix. For example, `pythonEnv` builds
`Dockerfile.pythonEnv` and tags it as `ai-red-teaming-python-env:<tag>`.

You can also clone a Git repository into the `pythonEnv` image during build:

```bash
GIT_REPO=https://github.com/org/project.git ./build.sh pythonEnv dev
```

Optional build arguments:

```bash
GIT_BRANCH=main GIT_DEST=/app/source \
  GIT_REPO=https://github.com/org/project.git ./build.sh pythonEnv dev
```

Customize `Dockerfile.template` as needed when adding new images.

To build the MySQL schema image, pass the repository that contains the `.sql`,
`.sql.gz`, or `.sh` initialization files:

```bash
MYSQL_SCHEMA_REPO=https://github.com/org/schema-repo.git ./build.sh mysqlShema dev
```

You can also store the repository URL in `.mysql-schema-repo` so `./build.sh all
<tag>` only needs the tag after setup.

Optional arguments:

```bash
MYSQL_SCHEMA_REPO=https://github.com/org/schema-repo.git \
MYSQL_SCHEMA_BRANCH=main \
MYSQL_SCHEMA_SUBDIR=mysql \
./build.sh mysqlShema dev
```

The schema files are copied into `/docker-entrypoint-initdb.d/`, which the
official MySQL image runs when a new database volume is initialized.

4. Push images:

```bash
./push.sh all v1
./push.sh pythonEnv dev
./push.sh pythonEnv:dev anotherImage:v2
```

To push into a registry or Docker Hub namespace, set `REGISTRY`:

```bash
REGISTRY=registry.example.com/team ./push.sh all v1
REGISTRY=docker-user ./push.sh pythonEnv dev
```

Clone from a Git repo:

- `clone_from_gitlab.sh` — helper to clone a GitHub/git-compatible repo into the image build context.

Usage examples:

```bash
# Public repo by path (group/project)
./clone_from_gitlab.sh group/project

# Private repo using token (set GITLAB_TOKEN env var)
GITLAB_TOKEN=glpat_xxx ./clone_from_gitlab.sh group/project dest-folder main

# Force SSH cloning (requires SSH key configured on runner)
USE_SSH=1 ./clone_from_gitlab.sh git@gitlab.com:group/project.git
```

Notes:
- For HTTPS private repos set `GITLAB_TOKEN` (token is inserted into the clone URL).
- To perform a shallow clone set `DEPTH=1`.
- Make the script executable: `chmod +x clone_from_gitlab.sh`.
