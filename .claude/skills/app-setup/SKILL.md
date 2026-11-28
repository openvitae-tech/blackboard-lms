---
name: app-setup
description: Set up a local BlackboardLMS development and test environment on a developer machine — system prerequisites, credentials, database.yml, databases, Tailwind build — and diagnose common setup errors. Use when a developer asks to set up, bootstrap or repair the app locally, or hits errors creating the database, booting Rails, or running specs for the first time.
---

# BlackboardLMS — Local App Setup

Bring a developer machine to the point where `bin/dev` serves the app and `bundle exec rspec` passes. Work through the steps in order, **checking before changing**: most steps are already done on a partly set-up machine. Report what you found and what you changed at the end.

## Ground rules

- **Never run `bin/setup` without asking.** It runs `db:drop` on the development database and deletes `config/database.yml` before recreating it. Ask first if `blackboard_development` exists or `config/database.yml` has local edits.
- **Never create, overwrite or print credentials or keys** (`config/master.key`, `config/credentials.yml.enc`). The developer fills these in. You can tell them which keys are required.
- Installing system packages (Homebrew/apt) changes the machine, not the repo. List what you plan to install and get a go-ahead.
- None of these steps should change tracked files. If `git status` shows changes afterwards, explain them.

## 1. Check prerequisites

Run these checks together and compare the results with the table:

```bash
cat .ruby-version; ruby -v; bundle -v
node -v; npm -v
psql --version; pg_isready
redis-cli ping
brew list --versions imagemagick ffmpeg vips glib   # macOS
```

| Dependency | Required | Notes |
|---|---|---|
| Ruby | version in `.ruby-version` | via rbenv/RVM; the Gemfile pins `~>` that version |
| Node.js | 22.x | needed for the Tailwind build (`flowbite` plugin) |
| PostgreSQL | 15.x | must be running (`pg_isready`) |
| Redis | 7.x | needed for Sidekiq in `bin/dev`; not for specs |
| ImageMagick | latest | Active Storage variants use `mini_magick`. **Also provides glib**, which Rails needs just to boot (see Troubleshooting) |
| FFmpeg | latest | video processing |
| Chrome | latest | system specs use Selenium headless Chrome (`spec/support/chrome.rb`) |

Install what's missing (after confirming):

```bash
# macOS
brew install imagemagick ffmpeg
# Ubuntu / Debian
sudo apt install imagemagick ffmpeg libglib2.0-0
```

You can run PostgreSQL and Redis in Docker if they aren't installed natively:

```bash
docker run -d --name postgresql -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=blackboard_development -p 5432:5432 postgres:15.4-bookworm
docker run -d --name redis -p 6379:6379 redis:7.2.6-alpine
```

## 2. Install dependencies

```bash
bundle check || bundle install
npm install
git config core.hooksPath .husky
```

During `npm install`, npm may say it skipped Puppeteer's postinstall script. That's fine for specs, because `Grover` is mocked there. Generating real certificate PDFs in development needs it: `npm install-scripts approve puppeteer && npm install`.

## 3. Credentials

| Environment | File | Committed? |
|---|---|---|
| test | `config/credentials/test.yml.enc` + `test.key` | **yes**, so nothing needs doing |
| development | `config/credentials.yml.enc` + `config/master.key` | no (gitignored) |

If `config/master.key` is missing, the **developer** has to create the development credentials. Tell them to run:

```bash
export EDITOR="code --wait"   # or vim
bin/rails credentials:edit
```

Then they paste the template from `config/credentials.yml.enc.example` and fill it in. These keys are required for local work: `secret_key_base` (from `bin/rails secret`), `password_verifier`, and `db.{database,username,password,host,port}`. `smtp`, `storage.aws` and `google` can stay as placeholders for local work. Wait for them to finish before going on.

## 4. database.yml

`config/database.yml` is gitignored. Only `config/database.yml.example` is committed. Every environment reads its connection settings from that environment's credentials (`db.*`).

```bash
[ -f config/database.yml ] || cp config/database.yml.example config/database.yml
```

## 5. Databases

**Test**, which is always safe:

```bash
bin/rails db:create RAILS_ENV=test
```

RSpec loads the schema automatically (`maintain_test_schema`).

**Development**, depending on what already exists:

- Fresh machine, no data to keep: `bin/setup` (bundle, database.yml, `db:drop db:create db:migrate`, `db:seed`).
- Existing data to keep: `bin/rails db:prepare` (creates the database if missing, otherwise migrates; never drops).

## 6. Build CSS

`app/assets/builds/` is gitignored and starts out empty.

```bash
bin/rails tailwindcss:build
```

`bin/dev` runs `tailwindcss:watch` (see `Procfile.dev`), so during development the CSS rebuilds whenever files change. When you're only running specs, build it again after style changes.

## 7. Verify

```bash
bundle exec rspec spec/models          # quick smoke test
bundle exec rspec                      # full suite, including engines
bin/dev                                # http://localhost:3000 (dev credentials needed)
```

Report the example and failure counts. Don't call the setup done until the suite passes or each failure has a stated cause.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `NoMethodError: undefined method 'active_storage' for ... Rails::Application::Configuration` at `config/application.rb` | `ruby-vips` can't find **glib** (`Could not open library 'libglib-2.0.0.dylib'`). Active Storage ignores the error only when it names libvips, so this one stops it loading. | `brew install imagemagick` (pulls in glib), or `brew install glib`. `vips` itself is optional. Confirm with `ruby -e 'require "bundler/setup"; require "active_storage/engine"; puts :ok'` |
| `No such file - config/database.yml` / database config errors | database.yml was never copied | Step 4 |
| `ActiveSupport::MessageEncryptor::InvalidMessage` / missing `secret_key_base` in development | `config/master.key` missing or doesn't match | Step 3 (the developer has to supply the key) |
| `PG::ConnectionBad` | PostgreSQL not running, or `db.*` credentials wrong | `pg_isready`; check `bin/rails credentials:show` (dev) |
| `Sprockets::Rails::Helper::AssetNotFound: The asset "tailwind.css" is not present` | CSS not built | `npm install && bin/rails tailwindcss:build` |
| System specs fail to start a browser | Chrome not installed | Install Google Chrome |
| Many `already initialized constant Gem::Platform::...` warnings | Bundler is older than the RubyGems that ships with the current Ruby | Harmless. To silence them: `gem install bundler && bundle update --bundler` (changes `Gemfile.lock`, so make that its own PR) |
| `already initialized constant ActiveStorage::VIPS_AVAILABLE` warnings | Rails loads its vips loader twice | Harmless; ignore |
