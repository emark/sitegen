# Sitegen - Static Site Generator

A Perl static site generator using Mojolicious and SQLite.

## Requirements

- Perl 5.30+
- SQLite3
- DBIx::Custom
- Mojolicious 9.39+

## Installation

### 1. Install Perl Dependencies

```bash
cpanm --installdeps .
```

Or with system packages (Debian/Ubuntu):
```bash
apt-get install libdbd-sqlite3-perl libmojolicious-perl
```

### 2. Configure Application

For a fresh checkout, run the setup script from the project root:

```bash
bash utils/setconf.sh
```

This creates missing configuration files, a SQLite schema, working directories
and a sample cron entry. It does not overwrite existing files or register a cron
job. Review `sitegen.conf` and `utils/site.env` before use. Set your own session
secret and admin credentials before exposing the application. Set `api_token`
if you use the booking API.

If you already have a development configuration in `devcfg/`, you can use it instead:

```bash
cp -sf devcfg/dev.sitegen.conf sitegen.conf
```

Or for other environments:
```bash
cp -sf devcfg/emark.sitegen.conf sitegen.conf
cp -sf devcfg/web.sitegen.conf sitegen.conf
```

### 3. Database Setup

For a new database with the generated defaults, run once from the project root:

```sh
sqlite3 db/sitegen.sql < db/schema.sql
```

If you have an existing database, check its schema separately. The setup script
does not migrate data. The booking table needs the `read` and `notify` columns.

## Running the Application

### Development Mode (with auto-reload)

```bash
morbo script/sitegen
```

The app will be available at `http://localhost:3000`

### Production Mode

```bash
./script/sitegen daemon
```

### Docker Deployment

Build the image:
```bash
docker build -t sitegen .
```

Run the container:
```bash
docker run -itd -p 80:3000 \
  --mount type=bind,src=${PWD}/sitegen.conf,dst=/sitegen/sitegen.conf \
  --mount type=bind,src=${PWD}/public/downloads,dst=/sitegen/public/downloads \
  --mount type=bind,src=${PWD}/db,dst=/sitegen/db \
  sitegen
```

## Configuration

Edit `sitegen.conf` to configure:

| Parameter | Description |
|-----------|-------------|
| `dsn` | SQLite database connection string |
| `login` / `pass` | Admin credentials |
| `prefix` | Table prefix |
| `sitename` | Site identifier |
| `url` | Public URL |
| `downloads` | Path to downloads directory |
| `static` | Static files output directory |
| `static_extension` | File extension for generated pages |

## Admin Panel

Access the admin interface at `/admin/` with credentials from config.

## Testing

The application tests in `t/basic.t` expect a separate development configuration
with the `3bear` booking templates and the test login defined in that file.
The setup test in `t/setconf.t` uses a fresh temporary directory and database.

```bash
prove -Ilib t/
```

Or run a single test:
```bash
perl -Ilib t/basic.t
```

## Project Structure

```
sitegen/
├── lib/
│   ├── Sitegen.pm                    # Main application
│   └── Sitegen/Controller/           # Controllers
├── templates/                         # Mojolicious templates
├── public/                           # Static assets
├── db/                               # SQLite databases
├── script/sitegen                    # Entry point
├── sitegen.conf                      # Runtime config
└── docs/                            # Documentation
```
