# TODO — Completar armas y disparo (issue #8)

**Estado:** implementación parcial en el árbol de trabajo; todavía no está validada ni lista para dar por cerrada.

## Contexto y alcance

Completar **[P0] Pistola hitscan: disparo, recarga y munición (#8)**. El cliente solicita disparos/recargas/cambio de arma; el host debe validar y consumir munición, ejecutar el hitscan y replicar daño/estado. La munición de reserva es infinita; cada arma mantiene su propio cargador al cambiar de slot. Se puede mover mientras se recarga. No disparar si el jugador está muerto o el juego está pausado/fuera de la partida. No atravesar paredes ni dañar compañeros. La penetración es una mejora futura y debe contar cuerpos penetrados.

El usuario autorizó probar estos tres seams:

1. `Weapon`: consumo, cadencia, recarga, bloqueo de disparo y estado persistente.
2. `Player3D`: equipar/cambiar armas sin reiniciar su munición.
3. Autoridad de host: validar solicitudes, colisiones y daño replicado.

El HUD de munición puede quedar para después; no es requisito para esta entrega.

## Cambios ya hechos (pendientes de revisión y validación)

- `shared/resources/weapon_stats.gd` y `data/weapons/*_stats.tres`: cambiados a `magazine_size`, `reload_time`, `range`, dispersión y pellets; valores diferenciados para pistola, escopeta y ametralladora.
- `entities/weapons/weapon.gd`: estado de cargador, cadencia, recarga, señales, sincronización de estado, sonido por `AudioManager` y flash provisional.
- `entities/player/player_3d.gd`: crea una instancia por slot y la conserva al cambiar; usa InputMap y solicita disparo/recarga/cambio al nivel.
- `gameplay/demo_level/demo_level_3d.gd`: RPC de solicitudes, validación en servidor, hitscan, dispersión, daño, penetración, sincronización de cargador, tracer y cambios relacionados para autoridad de daño/respawn.
- `shared/components/hurtbox_component.gd`: `apply_hit` ahora es RPC de autoridad.
- `project.godot`: añadidas acciones `shoot`, `reload`, `weapon_1..3` para ratón/teclado y mando.
- `entities/projectiles/shot_tracer.gd` y `.tscn`: efecto visual de hitscan. Se retiraron `bullet.gd`/`.tscn`; el disparo ya no debe depender de una bala física móvil.
- Existe un primer harness en `tests/test_runner.gd` y `tests/test_runner.tscn`, pero **no se ha conseguido una ejecución de pruebas fiable**.

## Pendiente — orden recomendado

- [ ] **Revisar el diff completo antes de seguir.** El worktree ya tenía cambios previos del usuario y de tareas anteriores; no revertirlos ni limpiar archivos ajenos. Mantener la eliminación de `entities/weapons/weapon.tscn` y el cambio externo de `EntityStats.move_speed`.
- [ ] **Compilar/validar scripts y escenas en Godot** y corregir todos los errores. Revisar especialmente `Vector3.is_finite`, `Basis.looking_at`, llamadas RPC, arrays tipados, la propiedad `current_weapon_index`, enum `GameManager.GameState` y la sintaxis de eventos InputMap.
- [ ] **Arreglar el harness de pruebas.** Debe esperar de forma fiable a cadencia/recarga, imprimir un resultado inequívoco y devolver fallo real si una aserción falla. Añadir los casos de persistencia del loadout y autoridad/daño en los tres seams acordados; no considerar verdes los tests por un proceso que termina con exit code 0 sin ejecutar las aserciones.
- [ ] **Validar munición/cadencia/recarga:** el primer disparo consume una bala; no se dispara durante el cooldown, con cargador vacío o recargando; al terminar se llena el cargador sin reserva limitada. El jugador puede seguir moviéndose durante la recarga.
- [ ] **Validar cambio de arma:** cada instancia conserva su cargador y estado de recarga al cambiar a otra y volver; solo se muestra la seleccionada. Confirmar las tres escenas/estadísticas y teclas 1/2/3 más los botones de mando.
- [ ] **Validar el hitscan:** la consulta incluye mundo y enemigos, excluye jugadores; la primera pared/obstáculo bloquea; no hay daño a compañeros; daño de enemigos se aplica una sola vez por impacto y se replica desde host. Comprobar dispersión, alcance y pellets de escopeta.
- [ ] **Validar seguridad de RPC en dos peers:** rechazar emisor sin jugador propio, slot no equipado, jugador muerto, partida pausada/fuera de estado `PLAYING`, cargador vacío y cooldown activo. Comprobar sincronía del cargador/recarga y muerte/respawn.
- [ ] **Penetración:** probar que el valor 0 para en el primer enemigo y que N permite atravesar exactamente N cuerpos, pero nunca paredes. Asegurarse de que la mejora futura modifica el valor en el servidor.
- [ ] **Completar audio:** los `.tres` actuales no asignan `fire_sound`; el código usa `AudioEvent`/`AudioManager`, pero no se oye disparo hasta asignar un evento con un sonido válido. No reutilizar `hurt.wav` como sonido de arma solo para aparentar cumplimiento.
- [ ] **Comprobar efectos:** el tracer visible y el muzzle flash se ven localmente y en peers; no deben causar daño por sí mismos. HUD opcional: conectar `ammo_changed`/`reload_started` si se decide incluirlo.
- [ ] Actualizar la documentación/GDD solo donde falten controles, cargador, recarga y comportamiento ya verificado; revisar los cambios existentes en `docs/gdd/gdd.md` y `docs/one-page-gdd.md` en vez de sobrescribirlos.
- [ ] Ejecutar `git diff --check` y revisar el diff final.

## Bloqueo de pruebas observado

Se localizó esta instalación de Godot 4.8:

```powershell
& 'C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --scene res://tests/test_runner.tscn
```

La ejecución headless falla al cargar GodotSteam: `libgodotsteam.windows.template_debug.x86_64.dll` está presente, pero devuelve **Error 127**. Después `NetworkManager` no puede resolver `SteamMultiplayerPeer`/`Steam`. Además, el harness actual no produjo un resumen fiable de pruebas. Resolver primero el entorno de ejecución o ejecutar las pruebas desde una configuración compatible; no tocar el plugin/GDExtension como workaround sin confirmar la causa.

## Precauciones de continuidad

- No restaurar `entities/weapons/weapon.tscn`: se eliminó deliberadamente por la conversación anterior.
- No revertir cambios previos en `player_stats.tres`, `slime_stats.tres`, `EntityStats`, GDD ni otros archivos del worktree.
- Mantener el audio de armas integrado con `AudioManager`; el campo `AudioEvent` debe poder asignarse desde los recursos.
