# Karaoke Host (Flutter)

Run the ESP32 Karaoke server directly from your phone—no ESP32 board needed. The Flutter app hosts the same local HTTP endpoints (`/`, `/tv`, `/key`, `/q`, `/add`, `/done`) over your home Wi-Fi and displays QR codes for friends and the TV player.

## Getting Started

### 1. Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- A Google account with a **YouTube Data API v3** key (see the [root README](../README.md#1-get-a-youtube-api-key))
- All devices (host phone, guests' phones, TV/laptop) connected to the **same Wi-Fi network**

### 2. Configure your API key (optional)
You can paste your key directly in the app, or pre-fill it using `.env`:

```powershell
cd flutter_app
copy .env.example.txt .env
```

Edit `.env` and set your key:
```env
YOUTUBE_API_KEY=YOUR_YOUTUBE_API_KEY
```

### 3. Run the app
With `.env`:
```powershell
flutter run --dart-define-from-file=.env
```

Without `.env`:
```powershell
flutter run
```

### 4. Start singing
1. On the host phone, tap **Start Karaoke Server**.
2. On your TV or laptop browser, open the **TV / Laptop Player** URL (or scan its QR code) and click **Start karaoke**.
3. On guests' phones, scan the **Phones (Remote)** QR code to search and add songs to the queue.

> Keep the host phone screen awake while hosting so the OS does not pause the local HTTP server.

## Security
- **Never commit `.env` or your real API key.** `.env` is already listed in `.gitignore`.
