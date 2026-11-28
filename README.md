# RuneMap

**RuneMap** is a location-based mobile exploration game inspired by *Pac-Man*, set in a runic and elemental universe. The application projects real-world routes onto an **OpenStreetMap / MapLibre** vector map, where players collect runes along GPS tracks and confront elemental spirits (Ether, Water, Fire, Earth) rendered with real-time GLSL shaders.

---

## Key Features

* **Real-Time Geolocation Navigation:** Continuous GPS tracking on OpenStreetMap vector tiles (MapLibre GL) with proximity detection for runes and points of interest.
* **Elemental Encounters & GLSL Shaders:** Custom real-time fragment shaders (`ether`, `water`, `fire`, `earth`, `fog`) written in GLSL and compatible with Flutter's Impeller rendering engine.
* **Offline-First Resilience:** Cascading fallback strategy for tracks (`FastAPI backend` $\rightarrow$ local `SharedPreferences` cache $\rightarrow$ bundled `default_tracks.json` assets) and conflict-free local/remote stats merging.
* **Profile, Achievements & Stats:** Experience points (XP), level progression, unlockable achievements (*Exploits*), and field statistics (completed tracks, distance traveled, runes absorbed, spirits sealed).
* **Adaptive Theme:** Full Material 3 **Dark Mode** and **Light Mode** support powered by a custom runic theme extension.

---

## Project Architecture

The system follows a decoupled three-tier architecture:

```text
┌──────────────────────────┐        HTTPS / JWT        ┌──────────────────────────┐
│       Flutter App        │ ◄───────────────────────► │       FastAPI Server     │
│  (MapLibre, GLSL Shaders │                           │  (Routers / Schemas)     │
│   & Offline Cache)       │                           └────────────┬─────────────┘
└──────────────────────────┘                                        │
                                                                    ▼
                                                       ┌──────────────────────────┐
                                                       │     CRUD & ORM Layer     │
                                                       │ (SQLAlchemy / GeoAlchemy)│
                                                       └────────────┬─────────────┘
                                                                    │
                                                                    ▼
                                                       ┌──────────────────────────┐
                                                       │    PostgreSQL / PostGIS  │
                                                       │  (Spatial Data WGS84)    │
                                                       └──────────────────────────┘


 .
├── api/                    # FastAPI routes, Pydantic schemas, and JWT authentication
│   ├── routers/            # HTTP endpoints (/auth, /tracks, /pois, /stats)
│   └── utils/              # Geometry conversion utilities (WKT / GeoJSON)
├── db/                     # Data access layer decoupled from the API
│   ├── core/               # SQLAlchemy engine & SessionLocal configuration
│   ├── crud/               # CRUD operations (tracks, POIs, user stats)
│   └── models/             # ORM models & PostGIS spatial columns (SRID 4326)
├── mobile/                 # Flutter mobile application (or Dart project root)
│   ├── assets/             # GLSL fragment shaders (.frag), offline tracks, and icons
│   └── lib/                # Screens, state managers, API services, and theme
├── docker-compose.yml      # Local stack orchestration (API + PostGIS + Adminer)
├── import_gpx.py           # CLI script to import GPX tracks into PostGIS
└── .env.example            # Backend environment variables template

```


## Backend Setup & Deployment
#### 1. Prerequisites
    Docker and Docker Compose
    
    Python 3.12+ (only required to run the local GPX import CLI script)

#### 2. Environment Configuration

Copy the template file and fill in your local credentials:

```bash
cp .env.example .env
```
#### Expected variables in .env:
```env
POSTGRES_USER=runemap_user
POSTGRES_PASSWORD=changeme_local_password
DB_HOSTNAME=db
DB_NAME=runemap_db

SECRET_KEY=replace_with_a_random_secret_key
ALGORITHM=HS256
ACCESS_TOKEN_EXPIRE_MINUTES=60
```

#### 3. Start the Stack with Docker Compose
```bash
docker compose up -d --build
```

#### Exposed local services:

    FastAPI & Swagger Docs: http://localhost:8000/docs

    PostgreSQL / PostGIS Database: localhost:5432

    Adminer Web UI: http://localhost:8080


#### 4. Import GPX Tracks into PostGIS

The import_gpx.py script parses a .gpx file, computes its geodesic length, generates PostGIS LineString / Point geometries (SRID 4326), and converts embedded waypoints into points of interest:

```python
python import_gpx.py path/to/track.gpx "Lake Loop" "Coastal route with 4 checkpoints" 30
```

## Flutter App Setup & Build
#### 1. Prerequisites

    Flutter SDK (stable channel, Dart 3+)

    A physical Android device (recommended for live GPS) or a configured emulator

#### 2. Network Configuration

Create an env.json file at the Flutter project root from env.example.json:

```json
{
  "API_BASE_URL": "http://10.0.2.2:8000"
}
```
(Use your machine's local Wi-Fi IP address when testing on a physical device, or your deployed production API URL).

#### 3. Run in Development Mode
```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

#### 4. Build the APK
```bash
flutter build apk --release --dart-define-from-file=env.json
flutter build apk --debug --dart-define-from-file=env.json
```
The packages are generated at build/app/outputs/flutter-apk/


## Credits & Assets

* **Map & Navigation Icons:** [Untitled UI Free Icons](https://www.untitledui.com/free-icons) (MIT License)
* **UI Elements:** [Holo UI by Wenrexa](https://wenrexa.itch.io/holoui)

