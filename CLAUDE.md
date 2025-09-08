# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a Flutter video editor application that implements VLLO-style cut editing functionality. The app allows users to import videos, split/delete segments on a timeline, preview with skipped deleted ranges, and export edited videos.

## Common Development Commands

### Running the Application
```bash
# Run on connected device/emulator
flutter run

# Run with specific device
flutter run -d <device_id>

# List available devices
flutter devices
```

### Building the Application
```bash
# Android APK
flutter build apk --release

# iOS (requires macOS with Xcode)
flutter build ios --no-codesign

# iOS with code signing
flutter build ios
```

### Development Tools
```bash
# Get dependencies
flutter pub get

# Analyze code for issues
flutter analyze

# Run tests
flutter test

# Run specific test file
flutter test test/widget_test.dart

# Format code
dart format lib/

# Clean build artifacts
flutter clean
```

### iOS-specific Setup
```bash
# Install iOS pods (run from ios/ directory)
cd ios && pod install && cd ..

# Update iOS pods
cd ios && pod update && cd ..
```

## Architecture

### Directory Structure
The project follows a feature-based architecture as specified in requirements:

```
lib/
  core/
    models/         # Data models (segment.dart)
    services/       # Business logic (ffmpeg_service.dart)
    utils/          # Utilities (time_format.dart)
  features/
    picker/         # Video picker functionality
    editor/
      logic/        # State management (editor_notifier.dart)
      ui/           # UI components
        widgets/    # Reusable widgets (timeline.dart)
  main.dart         # App entry point and routing
```

### Key Dependencies
- **video_player**: Video playback functionality
- **video_editor**: Timeline thumbnails and filmstrip generation
- **ffmpeg_kit_flutter_new_min_gpl**: Video processing (trim, concat, export)
- **file_picker**: File selection from device
- **path_provider**: Access to app directories
- **cupertino_icons**: iOS-style icons

### State Management
The app should use either ChangeNotifier or Riverpod for state management, particularly in the editor feature for managing video segments and playback state.

### FFmpeg Integration
FFmpeg commands are encapsulated in a service layer (ffmpeg_service.dart) with:
- Single segment export: Copy attempt first, then fallback to re-encode
- Multiple segments: Use trim/atrim with concat filter_complex
- Async handling to prevent main thread blocking
- Progress tracking via FFmpeg statistics

## Platform-specific Configurations

### Android
- Minimum SDK: 33+
- Permissions required in AndroidManifest.xml:
  - READ_MEDIA_VIDEO
  - READ_EXTERNAL_STORAGE (maxSdkVersion="32")

### iOS
- Minimum iOS version: 15+
- Required Info.plist entries:
  - NSPhotoLibraryUsageDescription
  - NSPhotoLibraryAddUsageDescription
- Requires pod install for FFmpegKit

## Testing Approach
- Widget tests in test/ directory
- Test video editing operations with mock services
- Ensure UI responsiveness with 60s 1080p video handling