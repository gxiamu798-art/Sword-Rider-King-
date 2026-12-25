# Sword Rider King

**An open-source 3D armored vehicle combat game built with Godot.**

Sword Rider King is an independent, community-oriented game development project focused on high-impact vehicle combat, responsive driving, modular 3D machines, and expandable gameplay systems. The initial target is Android, with Godot 4.8 as the current engine.

The project takes inspiration from the visual language and vehicle-combat concept of *The Beetle King (铁甲威虫之骑刃王)*. The long-term goal is to build a polished, accessible game that players can enjoy and that developers, artists, designers, and testers can help improve.

> **Development status:** Work in progress. This repository may contain incomplete systems and experimental assets. Planned features are not claims of completed functionality. Check the latest releases and test reports for verified status.

## Vision

Build an exciting 3D vehicle-combat game around a simple promise:

**Drive hard. Fight smart. Build your machine.**

The experience is intended to combine:

- **Skill-based driving** — responsive steering, acceleration, braking, drifting, and vehicle handling.
- **Impactful combat** — blade attacks, boosts, positioning, collisions, and readable combat feedback.
- **Distinct vehicles** — recognizable silhouettes, modular components, and meaningful vehicle characteristics.
- **Player expression** — room for vehicle customization, alternative configurations, and eventually community-created content.
- **Accessible play** — mobile-first controls and performance-conscious rendering, with broader platform support considered as the project matures.

## Current development focus

The first milestone is a stable, enjoyable single-player prototype. Scope will expand only after the driving and combat foundations are reliable.

1. Vehicle controller and touch controls.
2. One complete, high-quality 3D vehicle.
3. A test arena with camera, collision, and basic opponent behavior.
4. A complete 1v1 training match loop.
5. Performance, usability, and Android device testing.

Online multiplayer, large-scale progression, and extensive vehicle collections are not first-milestone commitments.

## Technology

| Area | Current choice |
| --- | --- |
| Engine | Godot 4.8 |
| Gameplay code | GDScript |
| Initial platform | Android |
| 3D asset pipeline | Blender → GLB / glTF → Godot |
| Initial game mode | Single-player 1v1 training prototype |

Technology choices may evolve when testing demonstrates a clear benefit.

## Open-source collaboration

This project aims to welcome contributions beyond programming. Useful contributions can include:

- Gameplay code, bug fixes, and performance improvements.
- 3D modeling, materials, animation, VFX, and sound.
- Vehicle handling, combat design, and balance testing.
- Android device testing and reproducible bug reports.
- Documentation, tutorials, translations, and project promotion.

Before contributing, please check the project roadmap and open issues. Changes should be focused, testable, and accompanied by clear notes about what was verified.

### Development standards

- Keep experimental work on feature branches; do not push unreviewed changes directly to the stable branch.
- Separate confirmed behavior from proposed or unfinished features.
- Report whether a change passed static inspection, automated tests, Godot runtime tests, or real-device tests.
- Include reproduction steps and logs when reporting bugs.
- Avoid adding large dependencies or changing core architecture without prior discussion.

## Project documentation

- [Original work research](docs/original_research.md)
- [Character reference](docs/characters.md)
- [Vehicle reference](docs/vehicles.md)
- [Combat rules and game design](docs/combat_rules.md)
- [Visual references and research methods](docs/visual_references.md)
- [Game design principles](docs/game_design_rules.md)

## Licensing and intellectual property

The source-code license and asset-licensing policy must be clearly established before the project is presented as a fully licensed open-source release. Until a license is added to the repository, all rights to the project code remain reserved by their respective authors; do not assume that code may be reused under an open-source license.

*The Beetle King*, its characters, names, vehicle designs, artwork, animation footage, and music may be protected by third-party intellectual-property rights. This is an independent, unofficial project and is not endorsed by or affiliated with the original rights holders. Open-sourcing this repository does not grant permission to redistribute third-party protected material. Any public release or commercial use involving such material requires appropriate rights clearance.

## Join the project

If you are interested in helping build an open, community-driven 3D vehicle-combat game, start by exploring the code, reviewing the issues, and sharing specific feedback.

**The goal is not just to publish source code. It is to build a game worth playing — together.**
