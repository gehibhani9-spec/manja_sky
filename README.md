# Manja Sky — 3D Kite Fighting Game

**Full realistic 3D kite combat with authentic Indian manja system, 8 maps, multiplayer, PBR rendering.**

---

## Features

### Core Gameplay
- **Physics-based kite flight** — Aerodynamic lift/drag, bridle geometry, line tension simulation
- **Authentic manja cutting** — 7 manja types (Saddi, 70%, 9-Cord, 12-Cord, 30% China, Chinese Nylon, Bareilly Gold)
- **Saw gesture combat** — Touch-optimized perpendicular swipe to cut opponent lines
- **Catch falling kites** — Reel in cut kites for bonus XP

### Maps (8 Indian Locations + Bhutan)
| Map | Region | Festival | Special Mechanic |
|-----|--------|----------|------------------|
| Chandni Chowk | Delhi | Makar Sankranti | Thermal streets |
| Sabarmati Riverfront | Ahmedabad | Uttarayan | River breeze |
| Marine Drive | Mumbai | Daily | Sea spray |
| Rajkot Rooftops | Rajkot | Uttarayan | Roof-hopping thermals |
| Dal Lake | Srinagar | Basant | Valley wind shifts |
| Rann of Kutch | Gujarat | Rann Utsav | Endless sky |
| Lodhi Gardens | Delhi | Winter | Tree gap threading |
| Paro Valley | Bhutan | Tsechu | Sanctuary zones |

### Manja System
| Manja | Cut Power | Durability | Type | Unlock |
|-------|-----------|------------|------|--------|
| Saddi | 0% | ∞ | Cotton | Default |
| **70% Manja** | **70%** | **60%** | Cotton | **Default** |
| 9-Cord | 85% | 45% | Cotton | Silver |
| 12-Cord | 95% | 30% | Cotton | Platinum |
| **30% China** | **55%** | **40%** | **Nylon** | **Silver** |
| Chinese Nylon | 100% | 10% | Nylon | Secret |
| Bareilly Gold | 80% | 55% | Cotton+Metal | Diamond |

### Multiplayer
- Nakama backend (self-hosted) or ENet relay
- Rollback netcode for responsive saw gestures
- 1v1 Duels, 4-8 player Free Sky, 2v2/3v3 Team Cut
- Replay system, spectator mode

### Visuals (PBR)
- Forward+ Vulkan renderer
- Screen-space reflections, SSAO, volumetric fog
- Procedural Nishita sky with time-of-day
- Manja-specific line shaders (glass shimmer, nylon transparency, iridescence)
- HDR bloom, ACES tonemapping, depth of field

---

## Project Structure

```
manja_sky/
├── project.godot
├── export_presets.cfg
├── autoload/
│   ├── Skyward.gd           # Global state, progression
│   ├── NetworkManager.gd    # Nakama/ENet multiplayer
│   ├── AudioManager.gd      # Manja-specific sounds
│   ├── InputManager.gd      # Touch/gamepad input
│   └── GameSettings.gd      # Graphics, accessibility
├── data/
│   ├── manja_presets.tres   # All manja definitions
│   ├── maps.tres            # All map definitions
│   ├── kite_parts.tres      # Frame/sail/tail parts
│   └── ai_archetypes.tres   # AI personalities
├── scenes/
│   ├── MainMenu.tscn
│   ├── Battle.tscn
│   ├── kites/
│   │   ├── PlayerKite.tscn
│   │   ├── RemoteKite.tscn
│   │   └── AIOpponent.tscn
│   ├── line/
│   │   ├── LineRenderer.tscn
│   │   └── IntersectionFX.tscn
│   ├── ui/
│   │   ├── ManjaSelector.tscn
│   │   ├── MapSelector.tscn
│   │   ├── KiteCustomizer.tscn
│   │   ├── SettingsMenu.tscn
│   │   ├── BattleHUD.tscn
│   │   ├── TensionIndicator.tscn
│   │   └── CutMeter.tscn
│   └── sky/
│       └── SkyEnvironment.tscn
├── scripts/
│   ├── physics/
│   │   ├── kite_aerodynamics.gd
│   │   ├── line_simulation.gd
│   │   └── wind_field.gd
│   ├── combat/
│   │   ├── saw_system.gd
│   │   ├── cutting_logic.gd
│   │   └── line_health.gd
│   ├── ai/
│   │   ├── behavior_tree.gd
│   │   └── archetypes.gd
│   ├── kite/
│   │   ├── PlayerKite.gd
│   │   └── RemoteKite.gd
│   ├── line/
│   │   ├── LineRenderer.gd
│   │   └── IntersectionFX.gd
│   ├── ui/
│   │   ├── MainMenu.gd
│   │   ├── ManjaSelector.gd
│   │   ├── MapSelector.gd
│   │   ├── BattleHUD.gd
│   │   ├── TensionIndicator.gd
│   │   └── CutMeter.gd
│   └── sky/
│       └── SkyEnvironment.gd
├── shaders/
│   ├── manja_line.shader
│   ├── kite_pbr.shader
│   ├── sky_atmosphere.shader
│   ├── intersection.shader
│   ├── ui_tension.shader
│   └── ui_cutmeter.shader
└── assets/
    ├── kites/ (GLTF + PBR textures)
    ├── maps/ (GLTF + PBR textures)
    ├── skies/ (HDR skyboxes)
    ├── audio/
    │   ├── manja/ (cut, pull, saw, hum per type)
    │   ├── ambience/ (per map)
    │   └── bgm/ (per map)
    └── ui/
```

---

## Building for Android (APK)

### Prerequisites
- Godot 4.3+ (Vulkan mobile support)
- Android SDK (API 24+)
- NDK r25+
- JDK 17+

### Export Setup
1. Open project in Godot 4.3+
2. Project → Export → Android
3. Configure keystore (debug.keystore for testing)
4. Set permissions: INTERNET, VIBRATE, ACCESS_NETWORK_STATE, WAKE_LOCK
5. Architectures: arm64-v8a (required for Vulkan)
6. Click "Export Project" → `builds/ManjaSky.apk`

### Termux Build (On-Device)
```bash
# Install Godot 4.3 headless
pkg install godot

# Export from command line
godot --headless --export-release "Android" builds/ManjaSky.apk

# Or debug build
godot --headless --export-debug "Android" builds/ManjaSky-debug.apk
```

### Install on Device
```bash
adb install builds/ManjaSky.apk
```

---

## Controls

### Touch (Default)
| Area | Action |
|------|--------|
| Left screen (bottom 40%) | Virtual joystick — fly direction |
| Right screen (top) | Line out/in slider |
| Right screen (bottom-left) | Brake (hold) |
| Right screen (bottom-right) | **Saw gesture** — swipe perpendicular to line |

### Gamepad
| Button | Action |
|--------|--------|
| Left Stick | Fly direction |
| Right Stick | Camera orbit |
| D-Pad Up / R1 | Line out |
| D-Pad Down | Line in |
| L1 | Brake |
| Circle / B | Saw gesture (auto-direction) |

### Keyboard (Testing)
| Key | Action |
|-----|--------|
| WASD | Fly |
| W / S | Line out / in |
| Shift | Brake |
| Space | Saw (mock) |
| P | Photo mode |

---

## Development

### Run in Editor
```bash
godot --editor
```

### Run Headless (Server)
```bash
godot --headless --script scripts/test_server.gd
```

### Asset Pipeline
- Kites: Blender → GLTF 2.0 with PBR textures (albedo, normal, roughness, metallic, AO)
- Maps: Blender → GLTF with collision meshes
- Sky: HDR panoramas (Poly Haven, HDRI Haven)
- Audio: OGG Vorbis, 44.1kHz

### Adding New Manja
Edit `data/manja_presets.tres` — add entry to `manja_types` array.

### Adding New Map
1. Create map GLTF in `assets/maps/<id>/`
2. Add PBR ground textures (albedo, normal, roughness, AO)
3. Add entry to `data/maps.tres`
4. Add HDR skybox to `assets/skies/`
5. Add music/ambience to `assets/audio/`

---

## Performance Targets

| Device Tier | Target FPS | Quality Preset |
|-------------|------------|----------------|
| Flagship (Snapdragon 8 Gen 2+) | 60 | Ultra |
| Mid-range (Snapdragon 7 series) | 60 | High |
| Budget (Snapdragon 6 series) | 30-60 | Medium |
| Low-end | 30 | Low |

### Optimizations
- GPU line rendering via MultiMesh
- Frustum culling for distant kites
- LOD for kite meshes
- Shader quality scaling
- Battery saver mode (30 FPS cap, reduced effects)

---

## Accessibility
- High contrast mode
- Colorblind support (protanopia, deuteranopia, tritanopia)
- Reduce motion (disable camera shake, particle bursts)
- Left-handed control swap
- Scalable UI text
- Haptic intensity slider

---

## Localization
- Hindi (default)
- English
- Gujarati
- Marathi
- More via CSV in `data/localization/`

---

## License
MIT License — See LICENSE file

**Assets**: CC0 / Self-created / Purchased (textures, audio)

---

## Credits
- **Engine**: Godot 4.3 (MIT)
- **Physics**: Custom spring-damper + aerodynamics
- **Network**: Nakama (Apache 2.0) / ENet (MIT)
- **Sky Model**: Nishita et al. (SIGGRAPH 1993)
- **Inspiration**: Pipa Combate, Indian kite fighting tradition

---

## Roadmap (Post-Launch)
- [ ] Tournament mode (brackets, seasons)
- [ ] Kite customization (frame, sail, tail, bridle)
- [ ] Replay sharing (video export)
- [ ] Voice chat (optional, proximity)
- [ ] Controller vibration patterns per manja
- [ ] AR spectator mode (phone as window)
- [ ] Cross-platform play (Android ↔ Linux)

---

**Built with 🪁 for the sky.**trigger Fri Jan  1 17:44:17 IST 2027
