# Digital Twin Pro — Release Candidate Notes

## Overview
This version represents the latest stable build of the Digital Twin Pro inventory management system. It includes advanced 3D visualization, AI-powered organization, and a robust database for tracking storage totes.

## Key Features
- **3D Visualization**: Isometric and 2D front views of the tote rack and floor parking area.
- **AI Organizer**: Uses Google Gemini to analyze inventory and suggest optimal placement with Saturn ring comet trails.
- **Manual Control**: Full control over tote styling, contents, and quantities.
- **Precision Navigation**: Auto-panning to selected totes and manual focal pinch zoom.
- **Security**: Hardened `.gitignore` to prevent sensitive data and large codebase dumps from being tracked.

## Recent Changes (RC)
- **Shadow Overhaul**: Shadows are now projected accurately onto the floor in the lower-left screen space, providing better depth cues for parked totes.
- **Manual Item Count**: Fixed manual quantity entry. Users can now click the item count to bring up a floating input at the top of the screen (preventing keyboard blockage) with a distinct Enter button.
- **Pan to Last Selected**: Added a dedicated button in the Warehouse Database to quickly return focus to the last selected tote.
- **Select Tote Mode**: New mode that compacts the view to show all totes at once with labels, facilitating quick selection.
- **Movement Stability**: Refined the movement and docking logic for smoother interaction.

## Canonical Path
- Project Root: `D:\FlutterApps\DigitalTwinPro`
- Code Base: `lib/` (models, screens, services, widgets)
