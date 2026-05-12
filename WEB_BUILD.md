# Web Build Commands

## Run in Chrome during development

```powershell
flutter run -d chrome
```

## Build the web version

```powershell
flutter build web
```

## Build the web version with release defaults

```powershell
flutter build web --release
```

## Output directory

After build, the web files are generated in:

```text
build/web
```

## Preview locally on another computer

Copy the whole `build/web` directory to the other computer, then start a static server inside that directory:

```powershell
python -m http.server 8000
```

Open in browser:

```text
http://localhost:8000
```

## Notes

- Do not open `index.html` directly with `file://`.
- If you want Flutter to target Chrome explicitly during local debugging, use `-d chrome`.
