# Use the the official Ruby image as a base
# Defaults to the version pinned in .ruby-version; CI overrides this build-arg
# so the image always matches it.
ARG RUBY_VERSION=3.4
FROM ruby:${RUBY_VERSION}-alpine

# Install runtime dependencies
# Node.js and pnpm are used to bundle JavaScript (esbuild) and CSS (sass)
# via jsbundling-rails / cssbundling-rails.
# Keep PNPM_VERSION in sync with "packageManager" in package.json.
ARG PNPM_VERSION=12.3.4
RUN set -eux; \
	apk add --no-cache \
		dumb-init \
		nodejs \
		npm \
		tzdata \
	; \
	npm install -g "pnpm@${PNPM_VERSION}"; \
	npm cache clean --force; \
	pnpm --version

WORKDIR /voctoweb

# Install required gems
ENV BUNDLE_FORCE_RUBY_PLATFORM=1
# do not remove the test dependencies to run test within docker container
# ENV BUNDLE_WITHOUT="development:test:doc"
ENV MAKEFLAGS="-j$(nproc)"
COPY Gemfile Gemfile.lock /voctoweb/
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]
# cargo and clang-dev build the commonmarker Rust extension, which needs a
# dynamically linked C runtime on musl (-crt-static)
RUN set -eux; \
	apk add curl; \
	apk add --no-cache --virtual .build-deps \
		cargo \
		clang-dev \
		g++ \
		git \
		gcc \
		libffi-dev \
		libxml2-dev \
		libxslt-dev \
		make \
		musl-dev \
		patch \
		postgresql-dev \
  		yaml-dev \
		build-base \
	; \
	\
  bundle config set --local with development \
	gem install -v 2.5.20 bundler; \
	RUSTFLAGS='-C target-feature=-crt-static' bundle install --jobs=$(nproc); \
	rm -r ~/.bundle; \
	\
	runDeps="$( \
		scanelf --needed --nobanner --format '%n#p' --recursive /usr/local/bundle/gems \
			| tr ',' '\n' \
			| sort -u \
			| awk 'system("[ -e /usr/local/lib/" $1 " ]") == 0 { next } { print "so:" $1 }' \
	)"; \
	apk add --virtual .voctoweb-rundeps $runDeps; \
	apk del .build-deps
