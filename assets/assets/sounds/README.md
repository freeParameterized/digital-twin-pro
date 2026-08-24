# Guitar Sound Samples

## Required Files

For high-fidelity audio playback, add the following sample files:

### Base Guitar Sample
- **File**: `guitar_a4.wav` (or `.mp3`)
- **Note**: A4 (440 Hz)
- **Format**: WAV (uncompressed) or MP3
- **Duration**: 0.5-1.0 seconds
- **Quality**: 44.1kHz, 16-bit or higher
- **Type**: Acoustic or electric guitar sample

### Recommended Sources

1. **Freesound.org** - Free, open-source samples
   - Search: "guitar A4" or "guitar 440hz"
   - License: CC0 or CC-BY (check license)

2. **Musical Artifacts** - Open-source music samples
   - https://musical-artifacts.com/
   - Search for guitar samples

3. **Sample Libraries**:
   - Spitfire Audio LABS (free)
   - BBC Symphony Orchestra (free tier)
   - Various open-source guitar sample packs

### File Placement

Place the sample file in: `assets/sounds/guitar_a4.wav`

The app will automatically pitch-shift this sample to play any note using just_audio's speed control.

### Alternative: Multiple Samples

For even better quality, you can provide samples for multiple notes (e.g., C4, E4, A4, C5) and the app will use the closest sample, reducing pitch-shifting artifacts.

## Metronome Sample (Optional)

- **File**: `metronome_click.wav`
- **Type**: Short click/tick sound
- **Duration**: < 0.1 seconds

