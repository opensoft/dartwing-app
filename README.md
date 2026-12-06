# DartWing Flutter Mobile

A Flutter application for DartWing, developed using containerized development environment with enhanced Warp terminal integration.

## Build Android from a public checkout

With Git, Flutter 3.35.7, JDK 17 or 21, and Android SDK Platform 36 installed,
run the following commands. The shared Flutter library is pinned as a public
Git submodule.

```bash
git clone --recurse-submodules https://github.com/opensoft/dartwing-app.git
cd dartwing-app
flutter pub get --enforce-lockfile
flutter build apk --debug --no-pub
```

For an existing checkout, run `git submodule sync -- lib/dart_wing` and
`git submodule update --init -- lib/dart_wing` after pulling the change.
Release signing uses the separate Android keystore configuration.

The debug gateway picker uses the default endpoints or the gateway entries in
`.env`. See [gateway.env.example](gateway.env.example) for the supported keys.

## 🚀 Quick Start (Warp Terminal - Recommended)

```bash
# Navigate to project directory
cd dartwing_flutter_frontend

# Check container status
beam-me-up status

# Start the container
beam-me-up start

# Connect to warpified environment
beam-me-up connect
```

## 📋 Prerequisites

### Required Software
- **Docker** - Container runtime
- **VS Code** with "Dev Containers" extension
- **Node.js** (LTS version) - Required for DevContainer CLI
- **DevContainer CLI** - `npm install -g @devcontainers/cli`
- **Warp Terminal** (recommended) - For enhanced workflow

### Complete Setup
- **Windows Users**: See [Windows Setup Guide](WINDOWS-SETUP-GUIDE.md)
- **All Platforms**: See [DevContainer CLI Setup](../DEVCONTAINER-CLI-SETUP.md)

## 🛠 Development Environment

This project uses the same containerized setup as the LedgerLinc project with:
- **Flutter SDK** pre-installed
- **Android SDK** and emulator support
- **Warpified environment** with Flutter shortcuts
- **AI assistant** support (optional)

## 📚 Documentation

- [Windows Setup Guide](WINDOWS-SETUP-GUIDE.md) - Complete Windows development setup
- [DevContainer README](README.devcontainer.md) - Container configuration details
- [DevContainer CLI Setup](../DEVCONTAINER-CLI-SETUP.md) - Organization-wide CLI setup

## 🔗 Related Resources

- [Flutter Documentation](https://docs.flutter.dev/) - Official Flutter docs
- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

---

**🌟 Enhanced with Warp Terminal integration for the best Flutter development experience!**
# Documentation update
