# Upmath LaTeX Renderer (Chinese Version)

Service for generating nice **SVG pictures from LaTeX equations** for web.

- Online demo: https://tex.xumin.net
- Upstream project: https://github.com/parpalak/i.upmath.me
- This fork: https://github.com/X2M7/i.upmath.me

## Contributors

| Contributor | Contributions |
| --- | --- |
| [<img src="https://avatars.githubusercontent.com/u/9402484?s=64&amp;v=4" width="32" height="32" align="middle" alt=""> @parpalak](https://github.com/parpalak) | Created the original Upmath renderer and its LaTeX-to-SVG pipeline. |
| [<img src="https://avatars.githubusercontent.com/u/239118790?s=64&amp;v=4" width="32" height="32" align="middle" alt=""> @X2M7](https://github.com/X2M7) | Maintains this fork and added Chinese typesetting, JPEG output and formula caching improvements. |
| [<img src="https://avatars.githubusercontent.com/u/5670917?s=64&amp;v=4" width="32" height="32" align="middle" alt=""> @Herbrant](https://github.com/Herbrant) | Added the initial Dockerfile and GitHub Actions workflow for Docker images. |
| [<img src="https://avatars.githubusercontent.com/u/1428088?s=64&amp;v=4" width="32" height="32" align="middle" alt=""> @jonaprieto](https://github.com/jonaprieto) | Corrected the README. |

`UpMath Build` also contributed [native TeX Live builds](https://github.com/X2M7/i.upmath.me/commit/8db5ab0ef121c3a457b4d350f085f32998b1d7d2) and [image verification](https://github.com/X2M7/i.upmath.me/commit/da88f75ae7b717f9a270de548d0ff7315b5f3c76) for amd64 and arm64.

[View the contribution graph on GitHub](https://github.com/X2M7/i.upmath.me/graphs/contributors)

---

## Run with Docker

### Pull from GHCR (recommended)

The Docker image is published to GitHub Container Registry.

Run:

```bash
docker run --rm -t -p 8080:80 ghcr.io/x2m7/i.upmath.me:latest
```

Then open:

- http://localhost:8080

Optional: run in background

```bash
docker run -d --name upmath -p 8080:80 ghcr.io/x2m7/i.upmath.me:latest
```

Stop and remove:

```bash
docker stop upmath
docker rm upmath
```

### Formula caching

Successful formula images use `Cache-Control: public, max-age=86400, s-maxage=15552000`
(one day in browsers, 180 days in shared caches). Formula errors and overload
responses use `no-store`. In EdgeOne, match the renderer host and URL prefixes
such as `/svg/*` and `/svgb/*`, not just a `.svg` suffix. Preserve the `c` and
`color` query parameters in the cache key, and do not override error responses
with a long status-code cache TTL.

Compressed formula URLs are resolved in the lightweight PHP pool. Nginx serves
cached images, including existing gzip-only SVGs, without entering the TeX
render queue. Only cache misses use the bounded queue and the two TeX workers.

Both Nginx templates include the SVG protections from upstream `ff8fea4`.
Direct navigation, image requests, and requests without `Sec-Fetch-Dest` receive
a CSP that blocks scripts. Legacy `object`, `embed`, and `iframe` requests retain
the inline baseline `postMessage` script, confined by `sandbox allow-scripts`
without `allow-same-origin`. Cache directories cannot be accessed externally.

Image responses include `Vary: Sec-Fetch-Dest` because their CSP differs by
embedding context. **Before deploying these templates behind EdgeOne, enable
the Vary feature for the renderer host** and ensure `Sec-Fetch-Dest` reaches the
origin. See [EdgeOne's Vary documentation](https://intl.cloud.tencent.com/zh/document/product/1145/54451).
An equivalent CDN configuration must vary its cache key on that request header,
including its absence; do not strip the existing `Accept-Encoding` variation.
After deployment, refresh the affected formula URLs so cached old response
headers do not remain active for the 180-day TTL. Verify direct-navigation and
embedded responses through the CDN as well as against the origin.

Keep generated images across container replacements with named volumes:

```bash
docker run -d --name upmath --restart unless-stopped \
  -p 127.0.0.1:8080:80 \
  --mount type=volume,src=upmath-cache,dst=/var/www/i.upmath.me/www/_cache \
  --mount type=volume,src=upmath-error-cache,dst=/var/www/i.upmath.me/www/_error \
  ghcr.io/x2m7/i.upmath.me:latest
```

Before replacing an existing container without these mounts, back up and migrate
its cache directories. Keep the previous container/image until the replacement
passes checks. Do not clear the entire CDN cache as part of a routine deployment.

The native Docker CI checks the homepage, generated JavaScript and cache
behavior in isolated containers, and saves raw vulnerability scan results for
the exact images it verifies. It does not publish or deploy. To repeat the
rendering and HTTP checks against a disposable container (the fixture writes its cache):

```bash
docker exec upmath-test chown www-data:www-data test/log test/result test/tmp
docker exec --user www-data upmath-test php test/autotest.php
docker exec upmath-test node test/http-delivery-smoke.mjs
docker exec --user www-data upmath-test php test/cache-fixture.php
docker exec upmath-test node test/cache-contract-smoke.mjs http://127.0.0.1
```

The full test compares the rendered TeX and both SVGO outputs (HTTP and CLI)
with the reference images. Use `--svgo-only` to test just the optimizers on
the reference SVGs. For a disposable container with port 80 mapped to
localhost:8080, run `python3 test/http-smoke.py http://127.0.0.1:8080` from
the host to check the editor, SVG and PNG endpoints.

A separate release must pass the security review against its exact image
digests. If the image is rebuilt, rerun the checks and scan it again; package
repositories may have changed since PR CI. Verify the versioned index and both
platform manifests in each destination before advancing any floating tag.

### Build locally (optional)

```bash
git clone https://github.com/X2M7/i.upmath.me.git
cd i.upmath.me
docker build -t i-upmath-me:local .
docker run --rm -p 8080:80 i-upmath-me:local
```

### Verify both Docker architectures without touching a deployment

With Docker Buildx and Trivy installed, run:

```bash
./scripts/verify-multiarch.sh amd64
./scripts/verify-multiarch.sh arm64
```

Both commands build local images only. Each starts a fresh container without a
published port, external network, or production volumes, checks math, Chinese
and TikZ output and cache behavior, and gates on HIGH/CRITICAL image findings.
Use a native ARM64 Docker host for final ARM acceptance; on an Apple Silicon Mac
Docker may emulate AMD64, so use a native AMD64 host as well for performance or
native-runtime comparisons. A clean scan is not proof that no vulnerability exists;
it covers components the scanner recognizes. In particular, review TeX Live
advisories separately for the standalone binaries.

The container exposes TeX binaries through `/opt/texlive/bin/` on both platforms.
With a manual install, adjust `TEX_PATH` in `config.php` to your local TeX bin
directory. The container builds the same final TeX Live 2025 package selection on
each architecture (based on the previous upstream profile), not a portable copy
of the upstream amd64 binary tree. The Docker image replaces the bundled DVI-to-SVG
converter with a source-built dvisvgm 3.7 on both platforms, pinned by SHA-256.
Keep the release and installer checksum in
`docker/install-texlive.sh` in sync when updating TeX Live.

---

## Manual installation

### Requirements

1. [TeX Live](https://www.tug.org/texlive/quickinstall.html) (recommended full installation).
2. `nginx` web server with [ngx_http_lua_module](https://github.com/openresty/lua-nginx-module) (Debian example: `nginx-extras`).
3. `php-fpm`. `proc_open()` must be enabled.
4. Node.js 24 and Yarn Classic (1.22.22).
5. `ghostscript` (used internally by `dvisvgm` TeX component).
6. Raster output: install `rsvg-convert` for PNG and JPEG, and enable PHP GD with JPEG support for JPEG output. `optipng` and `pngout` are optional PNG optimizers.

### Installation steps

Deploy files:

```bash
git clone https://github.com/X2M7/i.upmath.me.git
cd i.upmath.me
yarn install --frozen-lockfile
composer install
yarn build
```

Create the site config file:

```bash
cp config.php.dist config.php
nano config.php # specify TeX bin dir and other paths
```

Set up nginx:

```bash
sudo cp nginx.conf.dist /etc/nginx/sites-available/i.upmath.me
sudo nano /etc/nginx/sites-available/i.upmath.me
```

Enable the site and reload nginx (commands depend on distro; example):

```bash
sudo ln -s /etc/nginx/sites-available/i.upmath.me /etc/nginx/sites-enabled/i.upmath.me
sudo nginx -t
sudo systemctl reload nginx
```

Set up systemd unit for SVGO HTTP service:

```bash
sudo cp http-svgo.service.dist /etc/systemd/system/http-svgo.service
sed -i "s~@@DIR@@~$PWD~g" /etc/systemd/system/http-svgo.service
sudo systemctl start http-svgo
sudo systemctl enable http-svgo
```

---

## New features (this fork)

### 1) Chinese (CJK) support with pdfLaTeX

To support Chinese text in formulas while keeping `pdfLaTeX`, `document.php` was updated to include:

- `\usepackage[utf8]{inputenc}`
- `\usepackage{CJKutf8}`

And wrap document content with:

- `\begin{CJK}{UTF8}{gbsn}`
- `\end{CJK}`

Formulas containing Hangul use `kotex` instead, so the Chinese font does not
override the Korean glyphs.

You can add more LaTeX packages by appending additional `\usepackage{...}` lines in `document.php`.

### 2) Docker image includes CJK fonts/packages

The Docker build installs (for Chinese font support):

- `fonts-noto-cjk`
- `latex-cjk-all`

### 3) Optional: SVG recolor for dark mode

An optional solution is included to recolor SVG output only when a query parameter is provided:

- `?c=RRGGBB` or `?color=RRGGBB`

Default output stays unchanged. Cache keys are updated to prevent mixing outputs of different variants.
