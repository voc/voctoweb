# voctoweb
Voctoweb is a rails application that provides a “YouTube like” user interface to video, audio and pdf files; a meta data editor; and APIs. For more infomation about relations to other components see [c3voc Wiki](https://c3voc.de/wiki/software:voctoweb).

[![Tests](https://github.com/voc/voctoweb/actions/workflows/ci.yml/badge.svg)](https://github.com/voc/voctoweb/actions/workflows/ci.yml)
[![Code Climate](https://codeclimate.com/github/voc/media.ccc.de.png)](https://codeclimate.com/github/voc/media.ccc.de)

![Architecture overview](docs/architecture-overview.png)

## APIs

 Every talk (alias **event**, in other systems also called lecture, session or generic item) is assigned to exactly one **conference** (e.g. the _congress_ or lecture series like _datengarten_ or _openchaos_) and consists of multiple files alias **recordings**. These files can be video or audio recordings of the talk in different formats and languages (live-translation), subtitle tracks as srt or slides as pdf.


### Public GraphQL API

The newest API endpoint is at https://media.ccc.de/graphql, implementing a GraphQL endpoint with Apollo Federation. This allows clients to only request the attributes they need, while all data needed per screen can be fetched in a single request. We tried to clean up the type names and call talks `lecture` and files `resources` (previously known as recordings). Please create issues if you are missing anything.

#### Query a lecture with video format preference

``` graphql
query LectureQueryExample {
  lectureBySlug(slug: "36c3-10652-bahnmining_-_punktlichkeit_ist_eine_zier") {
    guid
    title
    subtitle
    persons
    slug
    originalLanguage
    video(prefer: [AV1, WEBM]) {
      label
      url
      mimeType
    }
    videos {
      label
      url
      mimeType
    }
  }
}
```

#### Query a conference with images

``` graphql
query ConferenceQueryExample {
  conference(id: "36c3") {
    acronym
    title
    logo(prefer: SVG) {
      url
      mimeType
      type
    }
    images {
      url
      mimeType
      type
    }
  }
}
```

#### Query promoted items/talks

``` graphql
query PromotedExample {
  promoted(first: 10) {
    nodes {
      guid
      title
      promoted
      conference {
        acronym
        title
      }
      video(prefer: MP4) {
        url
        mimeType
      }
    }
    pageInfo {
      hasNextPage
    }
  }
}
```


### Public JSON API

The public API provides a programmatic access to the data behind media.ccc.de. Consumers of this API are typically player apps for different ecosystems, see https://media.ccc.de/about.html#apps for a 'full' list. The whole API is "discoverable" starting from https://api.media.ccc.de/public/conferences ; Available methods:

    /public/conferences
    /public/conferences?include_empty=true
    /public/conferences/:acronym
    /public/conferences/:id
    /public/events
    /public/events/:guid
    /public/events/:id
    /public/events/recent
    /public/events/search?q=:term
    /public/recordings
    /public/recordings/:id

The id's are internal database ids, not to be confused with remote talk ids (alias pentabarf/frab id), e.g. https://media.ccc.de/public/events/2935 which is also accessible via https://media.ccc.de/public/events/f9d33869-f9a2-4570-9e9a-25c56e32082a. Same for conferences: https://media.ccc.de/public/conferences/54 is the same response as https://media.ccc.de/public/conferences/31c3.

Example:

``` bash
curl -H "CONTENT-TYPE: application/json" http://localhost:3000/public/conferences
```

The resulting JSON will contain URLs to each of the individual conferences. By
default only conferences that have at least one recorded event are listed
(matching what media.ccc.de shows). Pass `?include_empty=true` to also include
conferences that do not have any associated events yet.

Additionally the API for events and recordings uses RFC-5988 HTTP header based pagination to reduce the server load.

``` bash
curl -H "CONTENT-TYPE: application/json" "http://localhost:3000/public/events?page=10"
```

### Public Data Dump

If you want to do statistics or simular use-cases and the GraphQL API does not provide the necessary resolvers you can also download the full data dump which is also used as database fixtures for local development (see ./bin/setup or ./bin/update-data). So you can either setup a local postgres database, or parse the yaml files inside of https://media.ccc.de/system/voctoweb.dump.tar.gz yourself.


### Private REST API

The private API is used by our (video) production teams. They manage the content by adding new conferences, events and other files (so called recordings). All API calls need to use the JSON format. An example API client can be found as part of our publishing-script repository: https://github.com/voc/publishing/ . The `api_key` has to be added either as header `Authorization: Token token=<api_key>`, via query variable, or in the JSON request body – the examples below use `1234` as a `api_key` placeholder value.

Most REST operations work as expected. Examples for resource creation are listed on the applications dashboard page.

#### Create conference

You can use the API to register a new conference. The conference `acronym` and the URL of the `schedule.xml` are required.
However folders and access rights need to be setup manually, before you can upload images and videos.

``` bash
curl -H "CONTENT-TYPE: application/json" -H "Authorization: Token token=1234" -d '{
    "acronym":"37c3",
    "conference":{
      "title": "37C3: Unlocked",
	     "description": "The 37th Chaos Communication Congress (37C3) takes place in Hamburg, 27.-30.12.2023, and is the 2023 edition of the annual four-day conference on technology, society and utopia organised by the Chaos Computer Club (CCC) and volunteers.\r\n\r\nCongress offers lectures and workshops and various events on a multitude of topics including (but not limited to) information technology and generally a critical-creative attitude towards technology and the discussion about the effects of technological advances on society.",
      "slug": "congress/2023",
      "recordings_path":"congress/37c3",
      "images_path":"congress/37c3",
      "aspect_ratio":"16:9",
      "schedule_url":"https://fahrplan.events.ccc.de/congress/2023/fahrplan/schedule.xml"
    }
  }' "http://localhost:3000/api/conferences"
```

#### Create event


To add event (e.g. a talk or lecture) the conference it is part of via `acronym`, and define generate a random `guid`. You can add images to an event, like the poster image.  For an explanation what the `timeline_url` and `thumbnails_url` parameters are, see <https://timelens.io>.

``` bash
curl -H "CONTENT-TYPE: application/json" -H "Authorization: Token token=1234" -d '{
    "acronym": "37c3"
    "event":{
      "guid":"1c4d8ad8-e072-11e8-981a-6c400891b752",
      "slug":"37c3-22-qwerty",
      "title":"qwerty",
      "poster_url":"http://koeln.ccc.de/images/chaosknoten_preview.jpg",
      "thumb_url":"http://koeln.ccc.de/images/chaosknoten.jpg",
      "timeline_url":"http://koeln.ccc.de/images/chaosknoten.timeline.jpg",
      "thumbnails_url":"http://koeln.ccc.de/images/chaosknoten.thumbnails.vtt",
    }
  }' "http://localhost:3000/api/events"
```

#### Update event

``` bash
curl -i -X PATCH -H "CONTENT-TYPE: application/json" -H "Authorization: Token token=1234" -d '{
    "event":{
      "tags": ["foo", "bar", "baz", "2018"]
    }
  }' "http://localhost:3000/api/events/1c4d8ad8-e072-11e8-981a-6c400891b752"
```



#### Create recording

Recordings are added by specifying the parent events `guid`, an URL and a `filename`.
The recording length is specified in seconds.
  * other available methods: https://github.com/voc/media.ccc.de/blob/master/app/controllers/api/recordings_controller.rb
  * Available fields: https://github.com/voc/media.ccc.de/blob/master/db/schema.rb#L120-L135
  * Required fields: https://github.com/voc/media.ccc.de/blob/master/app/models/recording.rb#L9-L13
  * Allowed languages: https://github.com/voc/media.ccc.de/blob/master/lib/languages.rb
  * Example implementation: https://github.com/voc/publishing/

``` bash
curl -H "CONTENT-TYPE: application/json" -H "Authorization: Token token=1234" -d '{
    "guid":"1c4d8ad8-e072-11e8-981a-6c400891b752",
    "recording":{
      "filename":"some.mp4",
      "folder":"h264-hd",
      "mime_type":"video/mp4",
      "language":"deu"
      "size":"12",
      "length":"3600"
    }
  }' "http://localhost:3000/api/recordings"
```

#### Misc

Create news items

    /api/news

Update promoted flag of events by view count

    /api/events/update_promoted

Update view counts of events viewed in the last 30 minutes

    /api/events/update_view_counts


## Set up development environment

A convenient way to set up an environment for developing voctoweb is [Docker](https://www.docker.com).

First, install Docker and [Docker Compose](https://docs.docker.com/compose/) – you will probably find them in your distribution's package manager.

Then, clone this repository, make it your working directory, and run the following command:

```bash
bin/docker-dev-up
```

You can now reach the voctoweb frontend at `http://localhost.c3voc.de/`. The backend is at `http://localhost.c3voc.de/admin`, with the default username `admin@example.org` and the password `media123`. You can stop the running containers using *Ctrl-C*. To start them again, just run `docker compose up`.

The whole application directory is mounted into the containers, so all changes you make to the files are reflected inside the application automatically. To run commands inside the voctoweb container, run `docker compose run voctoweb $COMMAND`. If you ever need to rebuild the containers (because of new dependencies, for example), run the `docker compose build` command again.

JavaScript and CSS are bundled with esbuild and sass into `app/assets/builds/`, which is not checked in. `bin/docker-dev-up` builds them once; after changing anything under `app/javascript/` or `app/assets/stylesheets/` (or `package.json`), rebuild them with:

```bash
docker compose run voctoweb sh -c 'pnpm install && pnpm run build && pnpm run build:css'
```

The container keeps its own `node_modules` in a named Docker volume, so a `node_modules` directory built on the host (macOS, for example) is not used inside the Linux container. Remove it with `docker compose down -v` if you ever need a clean reinstall.

Image and video files in `docker/content` are tried first, if missing live data from media.ccc.de is used.

## Install for Production

### Ruby Version

See [`.ruby-version`](.ruby-version) for the required Ruby version.

### Dependencies

* redis-server >= 2.8
* elasticsearch
* postgresql
* nodejs

### Quickstart / Development Notes

``` bash
## for ubuntu 15.10

# install deps for ruby
sudo apt-get install git-core curl zlib1g-dev build-essential libssl-dev libreadline-dev \
libyaml-dev libsqlite3-dev sqlite3 libxml2-dev libxslt1-dev libcurl4-openssl-dev \
python-software-properties libffi-dev libgdbm-dev libncurses5-dev automake libtool bison

# install deps for voctoweb
sudo apt-get install redis-server libpqxx-dev

# install node.js
sudo apt-get install nodejs

# install rvm
gpg --keyserver hkp://keys.gnupg.net --recv-keys 409B6B1796C275462A1703113804BB82D39DC0E3 7D2BAF1CF37B13E2069D6956105BD0E739499BDB
\curl -O https://raw.githubusercontent.com/rvm/rvm/master/binscripts/rvm-installer
\curl -O https://raw.githubusercontent.com/rvm/rvm/master/binscripts/rvm-installer.asc
gpg --verify rvm-installer.asc rvm-installer
bash rvm-installer stable
source ~/.rvm/scripts/rvm

# install ruby
rvm install "$(cat .ruby-version)"

# install bundler
gem install bundler

# postgresql setup
sudo -u postgres -i
createuser -d -P voctoweb

# obtaining & setting up a voctoweb instance
git clone git@github.com:voc/voctoweb.git
cd voctoweb
bundle install
./bin/setup
rake db:migrate
rake db:fixtures:load
```

### Run Development-Server manually

``` bash
source ~/.rvm/scripts/rvm
rails server -b 0.0.0.0

# done
http://localhost:3000/ <- Frontend
http://localhost:3000/admin/ <- Backend
Backend-Login:
  Username: admin@example.org
  Password: media123
```

### Staging Environment

The staging instance runs at <https://media.test.c3voc.de> (host `app.media.test.c3voc.de`) and is deployed with Capistrano by the `Deploy staging` GitHub Action (`.github/workflows/deploy.yml`).

Pushing to a branch alone does **not** deploy anything, not even to the `staging` branch. That push only runs the tests and builds the `ghcr.io/voc/voctoweb:dev` container image. Staging is deployed in one of two ways:

* **Label a pull request with `deploy`.** After the tests pass, the PR's head branch is deployed. The label is then removed from all other open PRs, so it always marks the PR that is currently on staging.
* **Run the workflow manually** with any branch as `ref`, from the Actions tab or with:

  ```
  gh workflow run deploy.yml -R voc/voctoweb -f ref=<branch>
  ```

  If an open PR exists for that branch, it gets the `deploy` label.

Staging holds one branch at a time, so check which PR has the `deploy` label before you replace what's on it.

### Production Deployment Notes

Copy and edit the configuration file `config/settings.yml.template` to `config/settings.yml`.

You need to create a secret token for sessions, copy `env.example` to `.env.production` and edit.

#### Database Creation & Fixtures import

Setup your database in `config/database.yml` needed.

    rake db:setup
    ./bin/update-data

#### Services (job queues, cache servers, search engines, etc.)

    sidekiq

#### Puma

```puma.rb
#!/usr/bin/env puma

directory '/srv/www/media-site/current'
rackup "/srv/www/media-site/current/config.ru"
environment 'production'

pidfile "/srv/www/media-site/shared/tmp/pids/puma.pid"
state_path "/srv/www/media-site/shared/tmp/pids/puma.state"
stdout_redirect '/srv/www/media-site/current/log/puma.error.log', '/srv/www/media-site/current/log/puma.access.log', true

threads 4,16

bind 'unix:///srv/www/media-site/shared/tmp/sockets/media-site-puma.sock'
bind 'tcp://127.0.0.1:3080'

workers 2

on_restart do
  puts 'Refreshing Gemfile'
  ENV["BUNDLE_GEMFILE"] = "/srv/www/media-site/current/Gemfile"
end
```

#### First Login

Login as user `admin@example.org` with password `media123`. Change these values after the first login.

#### Videos on other hosts

Events can show videos which are hosted elsewhere, e.g. on a PeerTube instance. They are embedded, never copied to the CDN, and nothing is requested from the other host before the visitor agreed ("two-click solution"). Until then the page shows our own copy of the preview image.

1. Add the host in the admin backend under *Misc → External Video Hosts*, including its privacy policy and other parties that receive the visitor's IP address, such as a CDN. Videos on hosts not listed there are only linked.
2. Add the video with *Add External Video* on the event. If there are several copies, the lowest position is shown first and the others are offered as alternatives.

Run this daily to hide videos which are gone (on the second failed check in a row), so the next copy takes over:

    bundle exec rake voctoweb:external_videos:check

##### PeerTube import

*PeerTube import* on a conference in the admin backend links the videos of playlists, channels or accounts to the talks of its `schedule.xml`. Enter one source per line, optionally with a day and room if a playlist holds a single track:

    https://peertube.example/w/p/<id> | 2026-09-12 | Main hall
    https://other.example/c/<channel>

The preview compares titles and speakers and only preselects clear matches, the rest is up to you. Talks without an event get one, using the GUID of the schedule. Conferences without a schedule can create events from the videos instead. Importing again is safe, videos are recognized by their UUID.

##### Videos linked in the schedule

Some conferences, e.g. FOSDEM, publish their videos as files and link them in the `schedule.xml`. After downloading the schedule and enabling the host (for FOSDEM `video.fosdem.org`, with its download mirrors as other recipients), *Import videos linked in schedule* on the conference creates an event for every talk with a video. Run it again whenever new videos were published. Subtitles are offered as download only, as browsers refuse to load them from servers without CORS headers.

#### Authentik SSO for the admin backend

ActiveAdmin login also supports SSO via [Authentik](https://goauthentik.io) using OpenID Connect. To enable it:

1. In Authentik, create an **OAuth2/OpenID Provider** (confidential client) with redirect URI `https://<your-voctoweb-host>/admin/auth/authentik/callback` and scopes `openid email profile`.
2. Create an **Application** pointing to that provider.
3. Set the following environment variables for the voctoweb process:

       AUTHENTIK_ISSUER=https://authentik.example.com/application/o/<app-slug>/
       AUTHENTIK_CLIENT_ID=<client id from the provider>
       AUTHENTIK_CLIENT_SECRET=<client secret from the provider>
       AUTHENTIK_REDIRECT_URI=https://<your-voctoweb-host>/admin/auth/authentik/callback

On first SSO login a new `AdminUser` is created automatically (matched by email if one already exists), see `AdminUser.from_omniauth`.

