# Flutter Video Editor

A Flutter application that implements VLLO-style video cut editing functionality. This app allows users to import videos, split/delete segments on a timeline, preview with skipped deleted ranges, and export edited videos.

## Features

- **Video Import**: Pick MP4 videos from device storage
- **Timeline Editing**: Visual timeline with thumbnail filmstrip
- **Playhead Control**: Tap or drag to move the playhead position
- **Split Segments**: Divide video segments at the playhead position
- **Delete Segments**: Remove unwanted segments (visual deletion)
- **Skip Playback**: Preview plays only kept segments continuously
- **Export Options**: 
  - Single segment: Copy attempt with fallback to re-encode
  - Multiple segments: Concatenation using FFmpeg
- **Share & Save**: Open, share, or save exported videos to gallery

## Tech Stack

- Flutter 3.35.1
- video_player: Video playback (v2.10.0)
- video_editor: Timeline thumbnails generation (v3.0.0)
- ffmpeg_kit_flutter_new_min_gpl: Video processing (v1.1.0 - community fork)
- file_picker: Video file selection (v10.3.2)
- gal: Gallery saving (v2.3.2 - modern replacement for gallery_saver)
- share_plus: Sharing functionality (v11.1.0)
- open_filex: File opening (v4.7.0)

## Project Structure

```
lib/
  core/
    models/segment.dart          # Video segment data model
    services/ffmpeg_service.dart # FFmpeg command encapsulation
    utils/time_format.dart       # Time formatting utilities
  features/
    picker/picker_page.dart      # Video selection screen
    editor/
      logic/editor_notifier.dart # State management
      ui/editor_page.dart        # Main editor interface
      ui/widgets/timeline.dart   # Timeline component
  main.dart                      # App entry point
```

## Setup & Installation

### Prerequisites

- Flutter SDK 3.35.1 or higher
- Android Studio / Xcode
- FVM (Flutter Version Manager) - recommended

### Installation Steps

1. Clone the repository
```bash
git clone https://github.com/utsav-savani/supercodevideotask
cd supercodevideotask
```

2. Install dependencies using FVM
```bash
fvm flutter pub get
```

3. For iOS, install pods
```bash
cd ios
pod install
cd ..
```

## Building & Running

### Development

```bash
# Run on connected device/emulator
fvm flutter run

# Run with specific device
fvm flutter run -d <device_id>
```

### Build for Release

#### Android
```bash
fvm flutter build apk --release
# APK location: build/app/outputs/flutter-apk/app-release.apk
```

#### iOS
```bash
# Without code signing (for testing)
fvm flutter build ios --no-codesign

# With code signing
fvm flutter build ios
```

## Platform Configuration

### Android
- Minimum SDK: 33
- Target SDK: 34
- Permissions configured in AndroidManifest.xml:
  - READ_MEDIA_VIDEO
  - READ_EXTERNAL_STORAGE (for SDK ≤32)

### iOS
- Minimum iOS version: 14.0
- Deployment target: 13.0
- Info.plist permissions:
  - NSPhotoLibraryUsageDescription - "This app needs access to photo library to select videos for editing."
  - NSPhotoLibraryAddUsageDescription - "This app needs permission to save edited videos to your photo library."
  - NSCameraUsageDescription - "This app needs camera access to capture videos for editing."
  - NSMicrophoneUsageDescription - "This app needs microphone access to record audio with videos."

## Architecture Decisions

### 1. **State Management Pattern**
**Choice**: ChangeNotifier with ListenableBuilder
**Rationale**: 
- Direct integration with VideoPlayerController
- Simple state synchronization between video playback and UI
- Minimal boilerplate compared to more complex solutions like Bloc or Riverpod
- Sufficient for single-screen state management needs

### 2. **Feature-Based Directory Structure**
**Structure**: `features/picker` and `features/editor` with `core/` for shared components
**Rationale**:
- Clear separation of concerns between video selection and editing
- Scalable for future features (filters, effects, etc.)
- Shared core components prevent code duplication
- Follows clean architecture principles

### 3. **FFmpeg Service Layer**
**Implementation**: Dedicated service class with static methods
**Rationale**:
- Encapsulates complex FFmpeg command construction
- Provides consistent error handling across export operations
- Async/await pattern prevents UI blocking during processing
- Progress callbacks enable real-time user feedback
- Easy to mock for testing

### 4. **Segment-Based Video Model**
**Design**: VideoSegment class with start/end times and deletion status
**Rationale**:
- Enables non-destructive editing (segments marked as deleted, not removed)
- Supports precise timeline representation
- Allows for easy undo/redo implementation (future enhancement)
- Efficient for skip-playback calculation

### 5. **Custom Timeline Widget**
**Approach**: Custom widget using video_editor for thumbnails
**Rationale**:
- Full control over user interactions (tap, drag, seek)
- Optimized thumbnail caching for smooth scrolling
- Visual feedback for segment boundaries and playhead position
- Platform-agnostic touch handling

## Key Implementation Details

### Skip Playback
The app monitors playback position and automatically skips deleted segments by:
1. Checking current position against kept segments
2. Seeking to next valid segment when needed
3. Pausing when no more segments remain

### Export Strategy
- **Single Segment**: Attempts fast copy first (`-c copy`), falls back to re-encode on failure
- **Multiple Segments**: Uses filter_complex with trim/atrim and concat for seamless joining
- **iOS Compatibility**: H.264 Main@L4.1 profile with yuv420p pixel format for Photos app compatibility
- **Quality Settings**: Fixed CRF 23 for balanced quality/file size, AAC audio at 128kbps

### iOS Gallery Save Implementation
The app handles iOS-specific requirements for saving videos to Photos:
1. **Permission Management**: Uses both `Gal.requestAccess()` and `permission_handler` as fallback
2. **Format Validation**: Ensures MP4 container with iOS-compatible codec profiles  
3. **Codec Compatibility**: Forces H.264 Main@L4.1 profile (iOS Photos requirement)
4. **Error Handling**: Specific error messages for format/permission issues
5. **File Verification**: Checks file existence and size before save attempts

**Recent Fix**: Resolved iOS "file format not supported" error by:
- Setting explicit `-profile:v main -level:v 4.1` in FFmpeg commands
- Forcing `-pix_fmt yuv420p` pixel format for iOS compatibility
- Adding `-f mp4` container specification to ensure proper format

### Performance Considerations
- Async FFmpeg operations prevent UI blocking
- Timeline uses efficient thumbnail caching via video_editor package
- Video preview optimized for mobile device performance
- Progress tracking implemented for long export operations

## Testing

Run tests with:
```bash
fvm flutter test
```

## Known Limitations

### Current Constraints
1. **Format Support**: Only MP4 input/output format supported
2. **Export Quality**: Fixed quality settings (H.264 CRF 23, AAC 128kbps)
3. **Timeline Interaction**: No zoom/pan functionality, fixed timeline view
4. **Editing Features**: No undo/redo, no multi-select segments
5. **Performance**: Large video files (>1GB) may cause memory issues on lower-end devices
6. **Precision**: Seek accuracy dependent on video keyframe intervals

### Platform-Specific Issues
**iOS**: 
- Gallery save requires specific H.264 profiles (Main@L4.1 max)
- Permission handling varies between iOS versions
- FFmpeg processing slower than Android

**Android**: 
- Scoped storage limitations on Android 11+
- Some devices may have codec compatibility issues

### Technical Debt
- Hard-coded export parameters in FFmpegService
- Timeline widget could be more modular
- Limited error recovery mechanisms
- No offline capability indicators

## Future Enhancements

### Short-term (v2.0)
- **Multiple Format Support**: MOV, AVI input support
- **Quality Controls**: Adjustable export resolution and bitrate
- **Timeline Improvements**: Pinch-to-zoom, snap-to-segment
- **Undo/Redo**: Command pattern implementation

### Medium-term (v3.0)
- **Advanced Editing**: 
  - Transitions between segments
  - Audio level adjustments
  - Speed/slow-motion effects
- **Performance Optimization**:
  - Background processing
  - Improved memory management
  - Preview quality adaptation

### Long-term (v4.0+)
- **Professional Features**:
  - Audio waveform visualization
  - Frame-accurate editing
  - Color correction tools
  - Multi-track editing
- **Cloud Integration**:
  - Project backup/sync
  - Collaborative editing
  - Asset sharing

## Troubleshooting

### Common Issues

1. **iOS Gallery Save Fails**: 
   - **Error**: "File format not supported"
   - **Solution**: App now exports iOS-compatible H.264 Main@L4.1 profile automatically
   - **Verification**: Check Settings > Privacy > Photos for app permissions

2. **FFmpeg Processing Fails**: 
   - **iOS**: Ensure `pod install` completed successfully
   - **Android**: Check available storage space (exports require 2x video size)
   - **Solution**: Run `flutter clean` and rebuild

3. **Permission Denied Errors**:
   - **iOS**: Open Settings > [App Name] > Photos > "Add Photos Only" 
   - **Android**: Settings > Apps > [App Name] > Permissions > Storage
   - **Note**: iOS 14+ requires "Add Photos Only" permission specifically

4. **Timeline/Thumbnail Issues**:
   - **Cause**: Unsupported video codec or corrupted file
   - **Solution**: Try with standard MP4 files (H.264/AAC)
   - **Debug**: Check console for video_editor package errors

5. **Memory Issues with Large Videos**:
   - **Symptoms**: App crashes during export or preview
   - **Solution**: Use videos under 500MB for optimal performance
   - **Workaround**: Reduce video resolution before importing

### Debug Commands

```bash
# Clean build and dependencies
fvm flutter clean
fvm flutter pub get

# iOS: Reset pods completely
cd ios 
pod deintegrate
pod cache clean --all
pod install
cd ..

# Android: Clean build cache  
cd android
./gradlew clean
cd ..

# Check system health
fvm flutter doctor -v
fvm flutter analyze

# iOS simulator reset (if needed)
xcrun simctl erase all
```

### Platform-Specific Debugging

**iOS Development**:
```bash
# View iOS system logs
xcrun simctl spawn booted log stream --predicate 'process CONTAINS "Runner"'

# Check iOS permissions
xcrun simctl privacy booted grant photos com.yourcompany.supercodevideotask
```

**Android Development**:
```bash
# View Android logs
adb logcat | grep Flutter

# Check Android permissions
adb shell dumpsys package com.yourcompany.supercodevideotask | grep permission
```

## License

This project is created as a technical assessment and is not licensed for production use.
