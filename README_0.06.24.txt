BABEL 0.06.24 — Hybrid Rendering Engine (experimental)
Fusionner avec le projet existant. F5 jeu, F6 benchmark historique.
F4 bascule CPU / hybride hors rotation. F3 performances.
A/E rotation, R reset, V dithering.
Les cubes GPU sont prepares au debut de chaque rotation. Les primitives complexes
restent dans le pipeline CPU double buffer. Si elles sont presentes dans la zone
candidate, les angles GPU suivent les publications CPU (16 pas). Sinon animation
continue. Les faces internes GPU ne sont pas supprimees. Le moteur stable et les
collisions finales restent CPU. Preparation synchrone potentiellement couteuse.
Archive cumulative des correctifs 0.06.23.1, pas un projet Godot autonome.
Compilation Godot non testee dans cet environnement.
