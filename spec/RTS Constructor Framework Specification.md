## 1. Overview & Philosophy

The **RTS Constructor Framework** is designed for rapid prototyping of Command & Conquer-style RTS games with minimal coding. The core philosophy is **"modelling-first development"** - define units and buildings primarily through Blender models + TOML configs, with the framework handling gameplay logic, navigation, combat, and UI automatically.

### Target Users

- Game designers familiar with Blender basics and TOML format
    
- Mod creators wanting C&C-like behavior without deep programming
    
- Developers needing extensible RTS foundation with clear upgrade paths
    

### Framework Design Goals

- **Zero-code unit creation** for standard behaviors
    
- **Declarative configuration** via TOML
    
- **Plugin-based architecture** for custom behaviors
    
- **AI extensibility** through data APIs
    
- **Multi-phase delivery** from minimal prototype to full RTS
    

---

## 2. Core Architecture

### 2.1 Directory Structure

text

rts_framework/
├── addons/
│   └── rts_core/
│       ├── core/           # Engine systems (selection, movement, combat)
│       ├── abilities/      # Deploy, Dock, Harvest, etc.
│       ├── ai/            # Base AI + API for custom AI
│       ├── ui/            # GUI components (minimap, production menu)
│       ├── terrain/       # Terrain3D integration + navigation
│       └── importers/     # GLTF import plugins with Blender metadata
├── assets/
│   ├── units/
│   │   └── [unit_name]/
│   │       ├── model.glb
│   │       ├── config.toml
│   │       └── icon.png
│   ├── buildings/
│   │   └── [building_name]/
│   │       ├── model.glb
│   │       ├── config.toml
│   │       └── icon.png
│   └── maps/
│       └── [map_name]/
│           ├── terrain_data.tres
│           ├── navigation.bin
│           └── metadata.toml
├── scenes/
│   ├── main_menu.tscn
│   └── game_view.tscn
└── scripts/
    ├── game_manager.gd
    └── custom_ai.gd (user extends this)

### 2.2 Core Systems

| System                | Responsibility                                                             | Key Classes                                                     |
| --------------------- | -------------------------------------------------------------------------- | --------------------------------------------------------------- |
| **Entity Management** | Unit/building lifecycle, spawning, despawning                              | `RTS_Entity`(already present), `RTS_Factory`                    |
| **Selection**         | Click/drag selection, group management                                     | `RTS_Selector`, `RTS_GroupController`                           |
| **Movement**          | Pathfinding, formation, special navigation (amphibious, obstacle crushing) | `RTS_Movement`, `RTS_Navigation` (already present in RTS addon) |
| **Combat**            | Damage calculation, weapon types, ballistic arcs                           | `RTS_Weapon`, `RTS_DamageSystem`                                |
| **Production**        | Queue management, resource costs, building dependencies                    | `RTS_ProductionQueue`, `RTS_Building`                           |
| **Economy**           | Resource gathering, Tiberium-style fields, refinery docking                | `RTS_ResourceNode`, `RTS_Harvester`                             |
| **AI**                | Opponent decision-making, build orders, attack waves                       | `RTS_BaseAI`, `RTS_AIDataProvider`                              |

---

## 3. Blender Asset Pipeline

### 3.1 Naming Convention for Units (Vehicles)

**Required structure:**

text

UnitRoot (Empty plain axes)
├── Chassis (Mesh)
├── Turret (Mesh, optional)
├── TurretPivot (Empty plain axes, position determines rotation center)
├── Barrel (Mesh, optional for artillery)
├── BarrelPivot (Empty plain axes)
├── Muzzle (Empty plain axes)
├── Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR (Mesh, optional for wheeled vehicles)
└── DockingPoint (Empty plain axes, for harvesters)

**Rules:**

- Chassis must have collision mesh calculated from geometry
    
- TurretPivot Y-axis determines turret rotation plane
    
- BarrelPivot X-axis determines elevation (for artillery)
    
- Wheel meshes can be animated via script based on movement speed
    

### 3.2 Naming Convention for Buildings

**Required structure:**

text

BuildingRoot (Empty plain axes)
├── Base (Mesh)
├── Turret (Mesh, optional for defense)
├── TurretPivot (Empty plain axes)
├── SpawnPoint (Empty plain axes - where new units appear)
├── ExitPoint (Empty plain axes - where units drive out)
├── DockPoint (Empty plain axes - for harvesters/aircraft)
└── Ramp (Mesh, optional - for vehicle deployment)

### 3.3 Texture Atlas Convention

- Keep this simple! Modder should be able to start just dropping red or black 512x512 png on model he created
- Later - use single 2K PBR atlas 
- Only albedo strictly required, but metallic+roughness+normal could be supported in future 
	- That's natively supported by Godot, so having naming conventions for png will be enough - heavy_tank00.png for albedo, heavy_tank00_normal.png for normal map etc.
- Naming: `unitname_atlas.png` and `unitname_atlas.glossy.png`    
- UV mapping: 0-1 space, shell packing by mesh part

## 4. Factions
Instead of Nod, GDI  or some existing countries like in Generals, demo will have only two factions - Republic and Civilian (for neutral buildings, cars...)
Later should have configurable factions, so people will be able to configure them with toml's in low-code or no-code manner
## 5. UI Specification

### 5.1 Main Menu Screen

text

+-------------------------------------------------+
|                    RTS GAME                      |
|                                                   |
|           [CAMPAIGN] [SKIRMISH] [SETTINGS]       |
|                                                   |
|    +---------------------------------------+     |
|    |  Available Maps:                      |     |
|    |  > Desert Hills (2-4 players)        |     |
|    |    Twin Rivers (2 players)           |     |
|    |    Canyon Assault (4 players)         |     |
|    +---------------------------------------+     |
|                                                   |
|  Player: Human    Faction: Republic    Color: Blue   |
|  Opponent: AI (Easy)                             |
|                                                   |
|                [START GAME]                       |
+-------------------------------------------------+

### 5.2 In-Game HUD Layout (Generals/Tiberian Sun style)

text

+-----------------------------------------------------------------------+
| [⚡ 1500] [🪨 800]                                      [MINIMAP]      |
|                                                          +-------+      |
|                                                          |       |      |
|                                          [Menu] [TacMap] |  MAP  |      |
|                                                          |       |      |
|                                                          +-------+      |
|                                                  [◂] [▸] [+/-]         |
|                                                                         |
|                        [3D GAME VIEW]                                  |
|                                                                         |
|                                                                         |
|                                                                         |
|                                                                         |
+---------------------------------------+--------------------------------+
| [Power Bar] [Health]                  |  BUILDING MENU                  |
|                                        | +----------------------------+ |
| [Selected Unit Info]                   | | War Factory (Ready)        | |
|                                        | | [L] [M] [H] [A]            | |
|                                        | +----------------------------+ |
|                                        |                                |
|                                        | | Barracks                   | |
|                                        | | [I] [J] [R]                | |
|                                        | +----------------------------+ |
+----------------------------------------+--------------------------------+
|                    [MINIMAP] (alternate position if bottom)             |
+-------------------------------------------------------------------------+

### 5.3 GUI Component Specifications

|Component|Position|Features|
|---|---|---|
|**Resource Bar**|Top-right|Animated counters for credits, ore, power|
|**Minimap**|Bottom-right|Clickable, fog-of-war overlay, pings|
|**Production Palette**|Right side|Scrollable grid, cooldown overlays, hotkeys 1-9|
|**Command Bar**|Bottom-center|Move/Attack/Stop/Deploy/Guard buttons|
|**Unit Info**|Bottom-left|Health bar, rank, current order, custom stats|
|**Power Indicator**|Top-left|Green/yellow/red bar with percentage|

### 5.4 Minimap Features

- **Base colors**: Friendly (green), Enemy (red), Neutral (gray)
    
- **Structure icons**: Scaled squares (2x2 cells visible)
    
- **Pings**: Animated rings on alert (enemy sighted)
    
- **Tactical overlay**: Construction progress, radar sweep effect
    

---

## 6. Camera System (Generals-style)

### 6.1 Controls

- **Edge pan**: Move mouse to screen edge (configurable threshold)
    
- **Middle mouse drag**: Pivot around current target
    
- **Wheel**: Zoom in/out (smooth interpolation)
    
- **Right-click drag**: Rotate view (azimuth - 360°, pitch - 45° max)
    
- **Double-click unit**: Center and follow
    
- **Hotkeys**: `Home` = base view, `Backspace` = previous event location
    

### 6.2 Camera Parameters

gdscript
```
# Default camera behavior
var camera_config = {
    "zoom_min": 15.0,
    "zoom_max": 80.0,
    "rotation_speed": 120.0,  # degrees per second
    "pan_speed": 1000.0,       # units per second
    "edge_margin": 15,          # pixels from edge
    "inertia": 0.95,           # smooth stop
    "bounding_box": "map_limits"
}
```


---

## 7. Combat & Damage System

### 7.1 Damage Types

|Type|Effective Against|Ineffective Against|Visual Effect|
|---|---|---|---|
|**Kinetic (AP)**|Heavy armor|Light armor|Small white hit|
|**HE (Explosive)**|Buildings, Light armor|Heavy armor|Fireball|
|**Laser**|All armor (50% reduction)|N/A|Beam flash|
|**Flame**|Infantry, Light structure|Vehicles|Expanding fire|
|**Ion**|Heavy buildings|Infantry (overkill)|Blue arc|
|**EMP**|Mechanical units|Infantry|Electrical sparks|

### 7.2 Damage Calculation Formula

text

base_damage = weapon.damage
armor_multiplier = armor_table[damage_type][target_armor_type]
range_multiplier = 1.0 - (distance / weapon.range) * 0.3  # falloff at max range
if weapon.accuracy_roll():
    final_damage = base_damage * armor_multiplier * range_multiplier
else:
    final_damage = base_damage * 0.5  # glancing blow
    apply_suppression(target)  # reduces accuracy temporarily

### 7.3 Weapon Execution Models

|Model|Description|Performance|Use Case|
|---|---|---|---|
|**Mathematical**|Instant hit if in range|Fast|Most RTS weapons|
|**Hitscan**|Raycast + line of sight check|Medium|Lasers, snipers|
|**Particle**|Actual projectile physics|Heavy|Artillery, missiles|
|**Beam**|Continuous damage over time|Medium|Flamethrowers, Tesla|

---

## 8. Resource System (Tiberian Sun model)

### 8.1 Resource Fields

- **Resource nodes**: Blob fields (deformable meshes)
    
- **Harvesting**: Harvester gathers until full (1000 units)
    
- **Refinery docking**: Unload at refinery, adds to global resource pool
    
- **Field depletion**: Visual shader reduces opacity based on remaining resources
    
- **Regeneration**: Optional slow regrowth via map property
    

### 8.2 Harvester Logic

gdscript

state_machine = {
    "IDLE": "waiting at refinery",
    "MOVING_TO_FIELD": "pathfinding to nearest field",
    "HARVESTING": "at field, gathering animation",
    "RETURNING": "full cargo, moving to refinery",
    "DOCKING": "entering refinery platform",
    "UNLOADING": "resource transfer animation"
}

### 8.3 Economic Balance Parameters

- Start credits: 5000
    
- Harvester capacity: 1000
    
- Refinery unload rate: 200/second
    
- Field value: 10000 credits total
    

---

## 9. AI System Design

### 9.1 Base AI Architecture

``` gdscript
class_name RTSBaseAI

# Provided data APIs for custom AI
func get_game_state() -> AIGameState:
    return AIGameState.new({
        "units": get_all_units(team),
        "buildings": get_all_buildings(team),
        "resources": get_current_resources(),
        "enemy_positions": get_last_seen_enemies(),
        "tech_level": get_researched_tech(),
        "production_queues": get_current_orders()
    })

func get_combat_state() -> AICombatState:
    return AICombatState.new({
        "power_ratio": calculate_power_ratio(),
        "threat_map": generate_threat_map(),
        "vulnerable_flanks": find_weak_points(),
        "under_attack": is_being_attacked(),
        "damage_taken_last_10s": get_recent_damage()
    })

func get_economic_state() -> AIEconomicState:
    return AIEconomicState.new({
        "income_rate": resources_per_minute(),
        "spending_rate": spending_per_minute(),
        "idle_harvesters": count_idle_harvesters(),
        "resource_depletion_estimate": time_until_depletion()
    })
```


### 9.2 Default AI Behaviors (Stage 4)

|Difficulty|Build Delay|Attack Waves|Cheating|
|---|---|---|---|
|**Easy**|2x player time|Small (3-5 units)|No|
|**Medium**|1x player time|Medium (5-8 units)|1.2x resources|
|**Hard**|0.7x player time|Large (8-12 units)|1.5x resources|
|**Brutal**|0.4x player time|Massive (15+ units)|2.0x resources|

### 9.3 Custom AI Example (User Extension)

gdscript

extends RTSBaseAI
func make_decision(delta: float):
    var state = get_game_state()
    var combat = get_combat_state()
    
    if combat.power_ratio < 0.5:
        # We're losing, fall back and defend
        if state.resources > 2000:
            produce_unit("heavy_tank")
        set_global_targeting("DEFENSIVE")
    elif state.resources > 5000:
        # Rich, go aggressive
        produce_unit("artillery")
        set_global_targeting("AGGRESSIVE")
    
    # Custom behavior: artillery rush
    if count_units_by_type("artillery") > 4:
        form_artillery_line(state.enemy_positions)

### 9.4 AI Extensibility Points

- **Build order templates**: Define in TOML, AI selects based on scouted enemy
    
- **Tactical responses**: Scriptable reactions to specific unit types
    
- **Difficulty tuning**: Override multipliers in config
    
- **Personality traits**: Aggressive, defensive, balanced, economic
    

---

## 10. Terrain & Navigation

### 10.1 Terrain3D Integration

gdscript

# Terrain generation settings
terrain_config = {
    "heightmap_resolution": 512,
    "map_size": 1024,  # meters
    "max_height": 50,
    "erosion_steps": 4,
    "biome": "desert",  # desert, temperate, tiberium
    "cliff_texture": "res://textures/cliff_albedo.png"
}

### 10.2 Navigation Mesh Generation

- **Pre-baked**: Generate on map load (recommended)
    
- **Dynamic updates**: Buildings changing navigation (optional)
    
- **Special tags**: `amphibious_area`, `crushable_obstacle`
    

### 10.3 Pathfinding Modifiers

|Movement Type|Navigation Layer|Cost Multiplier|
|---|---|---|
|Ground (road)|0 (default)|0.5|
|Ground (rough)|1|1.5|
|Amphibious|2|1.0 (water) / 1.5 (land)|
|Flying|3|1.0 (direct path)|
|Crushable obstacles|N/A|Dynamic destruction|

### 10.4 Procedural Map Generation (Stage 5)

gdscript

# Wave Function Collapse parameters
wfc_config = {
    "tile_size": 16,
    "tile_types": ["grass", "rock", "ore", "water", "cliff"],
    "constraints_file": "res://maps/patterns/desert_constraints.json",
    "output_heightmap": true,
    "cell_automaton_smoothing": 2
}

---

## 11. Animation System

### 11.1 Supported Animation Types

- **Wheel rotation**: Speed-based continuous rotation
	- Wheels named LFWHEEL, RFWHEEL, RBWHEEL etc and rotates relative to -z front direction and unit speed
    
- **Turret tracking**: Smooth rotation toward target (yaw only)
    
- **Barrel/MLRS launcher elevation**: Pitch toward target for artillery
    
- **Deploy sequence**: Trigger on ability use
    
- **Dock animation**: Specialized for harvesters
    
- **Tread movement**: UV scrolling on tank treads
    

### 11.2 Animation Events (Blender NLA Strips)

- `deploy_start` → Lock movement, raise barrel
    
- `deploy_end` → Enable weapon, modify stats
    
- `harvest_loop` → Gather animation while at field
    
- `dock_enter` → Play when reaching refinery
    

---

## 12. Audio System

### 12.1 Audio Categories (Priority-based mixing)

1. **UI** (Highest) - Clicks, alerts
    
2. **Voice** - Unit responses, notifications
    
3. **Weapon** - Combat sounds
    
4. **Movement** - Engines, footsteps
    
5. **Ambient** (Lowest) - Wind, wildlife
    

### 12.2 Dynamic Audio Parameters

- **Pitch shift**: Based on unit speed (1.0x idle → 1.3x max speed)
    
- **Doppler effect**: For fast-moving projectiles
    
- **Distance attenuation**: 0dB at 10m, -20dB at 50m
    

---

## 13. Production Queue & UI

### 13.1 Factory Menu Design

- **Grid layout**: 4x3 icons per page
    
- **Hover tooltip**: Name, cost, build time, brief stats
    
- **Production states**: Idle → Queued → Building (progress bar) → Ready
    
- **Multiple factories**: Separate queues, units spawn from nearest factory exit
    

### 13.2 Waypoint System

- **Default rally**: Set by right-click after factory selected
    
- **Multiple waypoints**: Shift+click to set patrol route
    
- **Guard mode**: New units auto-defend rally point area
    

---

## 14. Multiplayer Foundation (Far future)

### 14.1 Network Architecture

- **P2P with host authority** (up to 8 players)
    
- **Deterministic lockstep** for replays
    
- **Delta compression** for low bandwidth
    

### 14.2 Sync Requirements

- Fixed timestep: 30 ticks/second
    
- Input delay: 2 frames (anticipatory)
    
- Desync detection: CRC checksum every 60 seconds
    

---

## 15. Open Questions & Future Considerations

### Q1: How to handle mixed weapon systems (e.g., tank with main gun + coaxial MG)?
Auto-use weapon based on target type - cannon against armoured vehicles, machinegun/fire/laser agains infantry, SA missles against aircrafts
If weapon A's range is bigger than weapon B - use weapon A first

**Proposed**: Weapon groups with fire mode selector (Auto, Hold Fire, Return Fire) accessible via UI panel.

### Q2: What about terrain deformation (Tiberium growth, craters)?

**Solution**: On phase 4 or later extend Terrain3D with decal system + heightmap modification queue; performance budget 2ms/frame.

### Q3: Support for multiple factions with unique tech trees?

**Architecture**: Faction data as TOML files referencing unit/building IDs. Tech tree validation script prevents invalid unlocks.

### Q4: How to implement stealth & detection (e.g., stealth tanks, sensor arrays)?

**Design**: Add `stealth = true` to unit config + `detection_range` to sensor buildings. Detection uses area2D overlap checks every 0.5 seconds.

### Q5: Save/Load system complexity?

**Minimal**: Save game state (positions, health, production queues) as JSON. Load triggers full map rebuild and unit spawning. Full save/replay post-Stage 4.

### Q6: Mod support for end users?

**Implementation**: Resource hotloading + mod manifest that overrides base configs. User places mod in `/mods/[modname]/` folder, enabled via launcher.

### Q7: Performance targets for unit counts?

**Targets**: 500 units (total) at 60fps on mid-range hardware. Mobile builds: 200 units at 30fps. Use LOD system for distant units.

### Q8: How to handle building placement preview & validation?

**Design**: Ghost mesh with green/red material. Validation checks: slope angle < 15°, no overlapping buildings, within build radius.

---

## 16. What I Would Add to This Framework

### 16.1 Visual Scripting for Behaviors (Stage 5)

Graph-based event system for special abilities without coding:

text

[Event: UnitDamaged] → [Condition: Health < 30%] → [Action: ActivateRageMode]

### 16.2 Replay System (Far future)

- Record input frames + random seeds
    
- Deterministic replay playback at variable speed
    
- Highlight reel with camera bookmarks
    

### 16.3 Logs and Performance Profiler Dashboard

- In-editor tool showing cost per system (pathfinding, combat, AI)
    
- Heatmap of navigation node usage
    
- Automatic bottleneck detection
    

### 16.4 Map Editor Integration (Stage 4 or 5)

- In-game map editor with terrain brushes
    
- Export to Terrain3D format
    
- Automatic navigation mesh baking
    

### 16.5 Campaign System (Stage 5)

- Mission scripting via TOML triggers
    
    toml
    
    [[triggers]]
    type = "enter_area"
    rect = [100, 200, 300, 400]
    action = "spawn_enemies"
    params = { type = "light_tank", count = 3 }
    
- Briefing screens with video/music support - very basic, mostly static png for screen like in Dune I
    
    

---

## 17. Minimal Prototype Roadmap

### Stage 1 (2-3 weeks)

- ✅ Camera movement (edge pan, zoom, rotate)
    
- ✅ Unit selection (click, drag square)
    
- ✅ Basic movement (navigation mesh, right-click move)
    
- ✅ Unit spawner via script
    
- ✅ Health bars and selection visual feedback
    

### Stage 2 (3-4 weeks)

- ✅ Factory building (static, can't move)
    
- ✅ Production menu UI grid
    
- ✅ Unit queue system with timers
    
- ✅ Basic attack (enemy detection, damage application)
    
- ✅ Two opposing teams (Friendly vs Enemy)
    

### Stage 3 (4-5 weeks)

- ✅ Artillery units (ballistic projectiles)
    
- ✅ Harvester (docking, resource gathering)
    
- ✅ Resource fields on map
    
- ✅ Wheel/track animations
    
- ✅ Turret rotation (yaw only)
    
- ✅ Barrel elevation for artillery
    

### Stage 4 (4-5 weeks)

- ✅ Main menu (map selection, difficulty)
    
- ✅ Minimap (click to jump, unit icons)
    
- ✅ Basic AI (build order, attack waves)
    
- ✅ UI polish (animations, sound effects)
    
- ✅ Deploy ability for artillery
    

### Total estimated time: 13-17 weeks solo development

---

## 18. Framework Success Metrics

|Metric|Target|Measurement|
|---|---|---|
|**Time to new unit**|< 10 minutes|Model import + TOML config|
|**New weapon type**|< 30 lines TOML|Weapon definition only|
|**Custom AI**|< 200 lines GDScript|Extend base class|
|**Frame rate (500 units)**|60 FPS|Profiler|
|**Mod loading**|Hot-reload|File watcher|
|**Learning curve**|1 day to basic RTS|User testing|

This specification provides a complete foundation for your RTS constructor framework with clear extension points for community contributions and future features.