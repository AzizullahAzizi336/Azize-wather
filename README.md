# Azize Weather 🌤️

A beautiful Flutter weather app with global city search, current conditions, hourly and 7-day forecasts, air quality, animated weather scenes, saved cities, and natural-sound playback support.

## Data sources
- Open-Meteo Forecast API (no API key required)
- Open-Meteo Geocoding API (global city search)
- Open-Meteo Air Quality API
- OpenStreetMap attribution for map-related place data

## Build APK
GitHub Actions builds a debug APK on every push to `main`.
Open **Actions → Android APK → Artifacts** to download `azize-weather-debug-apk`.

For a release APK, configure Android signing secrets and add a signed release workflow. Never commit signing keys or API secrets.

## Run locally
```bash
flutter pub get
flutter run
```

## Natural sounds
The app includes a sound player interface and looks for bundled clips under `assets/sounds/`. Add properly licensed recordings named `rain.mp3`, `thunder.mp3`, `wind.mp3`, and `birds.mp3`. Only distribute recordings you own or are licensed to use.

## Notes
Weather forecasts are estimates, not emergency alerts. Check local authorities for severe-weather warnings. Location permission is optional; city search works without it.
